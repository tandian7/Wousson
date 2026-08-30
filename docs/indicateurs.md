# Indicateurs et suivi par période

Décision de référence : [ADR-010](architecture/ADR-010-suivi-par-periode.md).

Le produit savait enregistrer et savait afficher l'instant. Il ne savait rien
dire de la durée — or c'est la durée qui fait décider.

## Quatre périodes

`day`, `week`, `month`, `year`. Rien d'autre.

Un trimestre est un regroupement de mois ; on l'ajoutera si un client le
demande. Un sélecteur de dates libres a été écarté : il demanderait deux
calendriers et la compréhension de ce qu'est une borne incluse. L'exploitant
veut « ce mois-ci », pas « du 1er au 31 ».

Le type PostgreSQL `public.period_grain` porte ces quatre valeurs. Une faute
de frappe est refusée par le type, pas silencieusement transformée en agrégat
vide — un écran vide sans erreur est le pire des deux mondes.

## Quatre dimensions, cinq fonctions

| Fonction | Ce qu'elle rend |
| --- | --- |
| `production_by_period` | œufs, alvéoles, casses, sales, jours saisis, taux de ponte |
| `livestock_by_period` | arrivages, mortalités, réformes, transferts, effectif de fin, taux de mortalité |
| `feed_by_period` | aliment consommé et acheté, poules-jours, ratio par poule et par jour |
| `finance_by_period` | dépenses, ventes, encaissements, marge — **par devise** |
| `production_cost_by_period` | coût de production par alvéole de 30 œufs |

Toutes ont la même signature : `(farm_id, grain, from, to)`.

Une fonction par dimension, et non une vue par croisement : seize vues
diraient seize fois la même chose et divergeraient à la première correction.

## Les règles qui les rendent justes

### Aucun agrégat n'est stocké

Ces fonctions somment les événements à chaque appel, comme la vue
d'effectif. [ADR-003](architecture/ADR-003-evenements-source-de-verite.md)
tient : un total stocké dérive dès qu'un événement est contre-passé, et
personne ne s'en aperçoit.

### `security invoker`, jamais `security definer`

Elles s'exécutent avec les droits de l'appelant, donc les politiques RLS des
tables sous-jacentes s'appliquent. Une fonction d'agrégat en `definer` serait
un tunnel qui traverse l'isolation multi-tenant en lecture — un seul mot dans
la déclaration, invisible à la relecture, et les chiffres d'un concurrent
deviennent lisibles.

C'est la septième mutation de `npm run test:mutations` : on injecte
délibérément ce `definer` et on exige que la suite le détecte.

### Une période sans donnée existe et vaut zéro

Les séries sont générées par `generate_series` sur la fenêtre demandée, puis
jointes aux données — jamais l'inverse.

Sans cela, un graphique sauterait les périodes vides et **ferait disparaître
une chute de production au lieu de la montrer**. C'est le défaut le plus
coûteux d'un tableau d'indicateurs : il ment dans le sens rassurant.

L'interface applique la même règle : `MetricTile` affiche « — » pour une
donnée absente et jamais « 0 ». Un mois sans collecte et un mois sans ponte
appellent des réactions opposées.

### Bornes incluses des deux côtés, sur la date métier

`from` et `to` sont toutes deux incluses. Elles portent sur
`collection_date`, `occurred_on`, `incurred_on`, `paid_on` — **jamais** sur
l'horodatage d'enregistrement. Une saisie faite lundi pour la journée de
dimanche appartient à dimanche.

Quatre fonctions qui somment des tables différentes peuvent diverger sur ce
qu'est « dans la période ». `supabase/tests/period-tracking.test.mjs` le fige
sur les quatre.

## Calculs qui ne sont pas ce qu'on croit

### Le taux de ponte n'est pas une moyenne de taux

Moyenner les taux quotidiens donnerait un poids égal à un jour à 500 poules
et à un jour à 50.

On divise le total d'œufs de la période par la somme des poules présentes
chaque jour saisi — c'est-à-dire le nombre d'œufs qu'une poule a réellement
pondu en moyenne, ce que l'éleveur veut savoir.

### Le taux de mortalité se rapporte au début de période

Le mesurer sur l'effectif de fin le sous-estimerait d'autant qu'il a été
fort, ce qui est exactement le mauvais sens.

### L'effectif est un état, pas un flux

`closing_count` est lu par `farm_population_at`, pas sommé sur la période.
Additionner les effectifs de douze mois n'aurait aucun sens.

### Le ratio d'aliment se divise par les poules-jours

Pas par l'effectif de fin. Quand le cheptel bouge en cours de période, seul
le cumul des effectifs quotidiens donne un « par poule et par jour » juste.

`CLAUDE.md` donne 120 g/jour/poule comme ordre de grandeur. Cette fonction
donne le ratio **réel** : l'écart avec la théorie signale un gaspillage, un
vol ou une erreur de saisie.

### La devise ne se mélange jamais

`finance_by_period` rend **une ligne par devise**. `docs/finance-billing.md`
interdit d'additionner deux monnaies, et cette fonction ne fait pas
exception. Une ferme guinéenne n'en emploie qu'une, mais masquer le problème
produirait un jour un total faux qui aurait l'air juste.

### Un coût par alvéole nul n'existe pas

`cost_per_tray` vaut `null` quand rien n'a été produit, jamais zéro : un coût
de zéro laisserait croire à une production gratuite.

## Ce qui est délibérément absent

**Aucune vue matérialisée.** À ce volume — une collecte par ferme et par
jour, soit ~365 lignes par ferme et par an — la somme directe est instantanée.
Une vue matérialisée ajouterait une question permanente : est-elle à jour ?
On la considérera quand une ferme aura plusieurs années d'historique, et ce
sera mesuré avant d'être décidé.

**Aucun cache côté application.** L'application ne parle qu'à Supabase
([ADR-008](architecture/ADR-008-supabase-source-unique.md)). Un agrégat mis
en cache localement rejouerait le défaut que l'ADR-008 a corrigé : afficher
une valeur d'hier sans le dire.

**Aucune comparaison de périodes.** Retirée du périmètre sur décision
produit. L'histogramme montre les périodes successives ; c'est ce qui permet
de voir une tendance, et un écart chiffré entre deux périodes n'apportait pas
assez pour justifier l'écran qu'il demandait.

**Aucune bibliothèque de graphiques.** `PeriodBars` dessine un histogramme
avec des `Container`. Une dépendance se demande avant d'être ajoutée, et ce
qu'on montre — une tendance sur quelques périodes — n'en justifie pas une.

## Côté Flutter

| Fichier | Rôle |
| --- | --- |
| `features/insights/domain/period.dart` | `PeriodGrain`, `PeriodWindow`, fenêtres par défaut |
| `features/insights/domain/period_metrics.dart` | une classe par dimension, `fromRow` |
| `features/insights/data/insights_repository.dart` | appelle les cinq fonctions RPC |
| `features/insights/presentation/` | sélecteur, tuiles, histogramme, écran |

La fenêtre par défaut dépend de la maille : 30 jours, 12 semaines, 12 mois,
5 ans. Une fenêtre unique donnerait soit un graphique illisible en maille
jour, soit une seule barre en maille année.

Chaque section de l'écran échoue **seule**. Un écran qui disparaît
entièrement parce qu'une des cinq fonctions a échoué prive l'exploitant des
quatre autres, qui vont bien.

## Ce qui reste à construire

* Seuils d'alerte : à partir de quel écart de taux de ponte prévient-on ?
* Export CSV d'une période, pour le comptable.
