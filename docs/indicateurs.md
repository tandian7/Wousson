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
| `production_by_period` | œufs, alvéoles, cassés, jours saisis, taux de ponte (ADR-053 : un œuf est bon ou cassé) |
| `livestock_by_period` | arrivages, mortalités, réformes, transferts, mises en ponte, effectif de fin, taux de mortalité |
| `feed_by_period` | aliment consommé et acheté, poules-jours, ratio par poule et par jour |
| `finance_by_period` | dépenses payées, ventes, encaissements, marge sur consommation — **par devise** |
| `production_cost_by_period` | coût par alvéole de 30 œufs, aliment consommé, autres dépenses, achats d'aliment mis en stock, et coût d'élevage des poussins à côté |

Toutes ont la même signature : `(farm_id, grain, from, to)`.

`livestock_by_period` et `feed_by_period` prennent en plus une **catégorie
facultative**. Sans elle, elles rendent le total, comme avant l'ADR-021 : un
écran qui n'a pas besoin de la distinction ne change pas d'appel.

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

On divise le total d'œufs de la période par la somme des **pondeuses**
présentes chaque jour saisi — c'est-à-dire le nombre d'œufs qu'une poule a
réellement pondu en moyenne, ce que l'éleveur veut savoir.

Les pondeuses présentes un jour sont celles de cette date, **événements du
jour compris** : une mise en ponte, un arrivage, une mortalité ou une réforme
du jour comptent le jour même. Le formulaire de collecte, Ponte et l'accueil
lisent la même fonction, `layers_counted_on` (amendement du 12 décembre 2026 à
l'[ADR-021](architecture/ADR-021-le-cheptel-se-compte-en-deux-categories.md)).

Les poussins ne sont jamais au dénominateur ([ADR-021](architecture/ADR-021-le-cheptel-se-compte-en-deux-categories.md)).
Les y laisser ferait tomber le taux de moitié le jour d'un arrivage de
poussins, sans qu'une seule pondeuse ait changé.

S'il n'y a aucune pondeuse déclarée ce jour-là, le taux est **vide et
expliqué** — « aucune pondeuse déclarée à cette date ». La collecte, elle,
reste enregistrée : un comptage d'œufs réel ne se perd pas pour une saisie
administrative en retard.

### Le taux de mortalité se rapporte au début de période, **plus les entrées**

Le mesurer sur l'effectif de fin le sous-estimerait d'autant qu'il a été
fort, ce qui est exactement le mauvais sens.

Mais le seul début de période ne suffit pas : un lot de poussins arrivé le 5
du mois donne un dénominateur nul, donc aucun taux, précisément le mois où la
mortalité est la plus forte. On divise donc par **effectif de début +
entrées de la période** — arrivages, transferts reçus et mises en ponte.

La formule est la même pour les deux catégories, et le taux se calcule
séparément pour chacune. Deux formules pour un même taux divergeraient à la
première correction.

### L'effectif est un état, pas un flux

`closing_count` est lu par `farm_population_at`, pas sommé sur la période.
Additionner les effectifs de douze mois n'aurait aucun sens.

### Le ratio d'aliment se divise par les poules-jours

Pas par l'effectif de fin. Quand le cheptel bouge en cours de période, seul
le cumul des effectifs quotidiens donne un « par poule et par jour » juste.

`CLAUDE.md` donne 120 g/jour/poule comme ordre de grandeur. Cette fonction
donne le ratio **réel** : l'écart avec la théorie signale un gaspillage, un
vol ou une erreur de saisie.

Il se demande **par catégorie**. Un ratio global mélangerait 120 g/j de
pondeuse et 45 g/j de poussin, et ne voudrait plus rien dire. La consommation
ne retient alors que les articles d'aliment de cette catégorie, et les
poules-jours que son effectif.

### La devise ne se mélange jamais

`finance_by_period` rend **une ligne par devise**. `docs/finance-billing.md`
interdit d'additionner deux monnaies, et cette fonction ne fait pas
exception. Une ferme guinéenne n'en emploie qu'une, mais masquer le problème
produirait un jour un total faux qui aurait l'air juste.

### L'aliment pèse quand il sort du stock

L'achat d'aliment entre en stock ; il ne pèse ni sur la marge ni sur le coût
de l'alvéole le jour où il est payé. La charge naît à la sortie (consommation
ou perte), valorisée au coût moyen pondéré des entrées de l'article à cette
date. `expenses` reste la caisse, achats compris, et s'affiche à part. Voir
l'[ADR-045](architecture/ADR-045-le-cout-suit-la-consommation.md).

### Un coût par alvéole nul n'existe pas

`cost_per_tray` vaut `null` quand rien n'a été produit, jamais zéro : un coût
de zéro laisserait croire à une production gratuite.

### Le coût par alvéole ignore les poussins

Il ne retient que les dépenses **pondeuses et communes**. Les dépenses
poussins sortent dans `rearing_cost`, sur la même ligne de résultat — un seul
appel, donc les deux chiffres s'affichent toujours ensemble.

Ce n'est pas le calcul comptablement juste : le coût d'élevage devrait être
transféré aux pondeuses à la mise en ponte, puis amorti. Le produit n'a pas
de comptabilité d'amortissement, et un `TODO(PRODUCTION)` renvoie à
l'[ADR-021](architecture/ADR-021-le-cheptel-se-compte-en-deux-categories.md).
Afficher l'alvéole seule laisserait croire que l'élevage est gratuit.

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

La fenêtre par défaut dépend de la maille : 30 jours, 12 mois,
5 ans. Une fenêtre unique donnerait soit un graphique illisible en maille
jour, soit une seule barre en maille année.

Chaque section de l'écran échoue **seule**. Un écran qui disparaît
entièrement parce qu'une des cinq fonctions a échoué prive l'exploitant des
quatre autres, qui vont bien.

## Ce qui reste à construire

* Seuils d'alerte : à partir de quel écart de taux de ponte prévient-on ?
