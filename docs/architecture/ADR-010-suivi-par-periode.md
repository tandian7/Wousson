# ADR-010 — Suivi par période : jour, semaine, mois, année

**Statut** : accepté
**Date** : 2026-08-28
**Portée** : indicateurs, agrégats, performance
**S'appuie sur** : [ADR-003](ADR-003-evenements-source-de-verite.md) et
[ADR-009](ADR-009-la-ferme-porte-le-cheptel.md)

## Contexte

Le produit savait enregistrer et savait afficher l'instant : l'effectif du
jour, la collecte du jour, le stock courant. Il ne savait rien dire de la
durée.

Or c'est la durée qui fait décider. « Combien d'œufs ce mois-ci », « la
mortalité a-t-elle augmenté cette semaine », « quelle marge sur l'année » :
aucune de ces questions n'avait de réponse, alors que toutes les données pour
y répondre étaient en base.

`CLAUDE.md` demande que « le coût de production réel par alvéole et la marge
nette soient accessibles en moins de trois clics ». Sans agrégat par période,
c'était impossible.

## Décision

**Quatre périodes, quatre dimensions, une seule mécanique.**

Périodes : `day`, `week`, `month`, `year`. Rien d'autre. Un trimestre est un
regroupement de mois qu'on ajoutera si un client le demande ; l'inventer
maintenant serait une cinquième colonne à maintenir sans usage.

Dimensions suivies :

| Dimension | Ce qu'on suit |
| --- | --- |
| Production | œufs ramassés, alvéoles, casses, sales, taux de ponte moyen |
| Cheptel | effectif de fin de période, arrivages, mortalités, réformes, taux de mortalité |
| Aliment | quantité consommée, consommation par poule et par jour |
| Finances | dépenses, ventes, encaissements, marge |

### La mécanique

Une **fonction unique** par dimension, prenant la ferme, la période et une
fenêtre de dates. Pas une vue par croisement : seize vues diraient seize fois
la même chose et divergeraient à la première correction.

```sql
public.production_by_period(farm_id, grain, from, to)
public.livestock_by_period(farm_id, grain, from, to)
public.feed_by_period(farm_id, grain, from, to)
public.finance_by_period(farm_id, grain, from, to)
```

`grain` est un enum PostgreSQL `public.period_grain`, pas une chaîne : une
faute de frappe doit être refusée par le type, pas produire un agrégat vide.

Le regroupement s'appuie sur `date_trunc`, qui connaît déjà les semaines ISO
et les années civiles. Réimplémenter « quel lundi précède le 3 mars » serait
une source de bugs qu'aucun test ne rattraperait tous.

### Trois règles qui les rendent justes

**1. Aucun agrégat n'est stocké.** Ces fonctions somment les événements à
chaque appel, comme la vue d'effectif. L'ADR-003 tient : un total stocké
dérive dès qu'un événement est contre-passé, et personne ne s'en aperçoit.

**2. `security invoker`, jamais `security definer`.** Ces fonctions
s'exécutent avec les droits de l'appelant, donc les politiques RLS des tables
sous-jacentes s'appliquent. Une fonction d'agrégat en `definer` serait un
tunnel qui traverse l'isolation multi-tenant en lecture — exactement le genre
de faille qui ne se voit pas à la relecture.

**3. Une période sans donnée existe et vaut zéro.** Un mois sans collecte
n'est pas un mois absent du tableau : c'est un mois à zéro œuf, et c'est une
information. Les séries sont donc générées par `generate_series` sur la
fenêtre demandée, puis jointes aux données — pas l'inverse. Sans cela, un
graphique sauterait les périodes vides et lisserait une chute de production
en la faisant disparaître.

### La semaine a quitté l'interface, pas la base

*Ajouté après coup.* Le sélecteur ne propose plus que **jour, mois, année**.

La maille semaine produisait des libellés de barres illisibles — douze
« 14/03 » à la suite, impossibles à distinguer d'une maille jour — et
personne ne pilote une ferme à la semaine : on compte la journée, on arbitre
au mois, on compare à l'année.

`period_grain` conserve `'week'` côté PostgreSQL, et les fonctions
d'agrégation continuent de l'accepter. Retirer une valeur d'un enum
PostgreSQL est une opération lourde, et celle-ci ne gêne personne :
l'application ne l'envoie simplement plus. La rétablir coûterait une ligne
dans `PeriodGrain`, plus le libellé de barre qui reste à trouver.

## Ce qui est délibérément absent

**Aucune vue matérialisée.** À ce volume — une collecte par ferme et par
jour, soit ~365 lignes par ferme et par an — la somme directe est
instantanée. Une vue matérialisée ajouterait une question à laquelle il
faudrait répondre en permanence : est-elle à jour ? On la considérera quand
une ferme aura plusieurs années d'historique, et ce sera mesuré avant d'être
décidé.

**Aucun cache côté application.** L'application ne parle qu'à Supabase
(ADR-008). Un agrégat mis en cache localement rejouerait le défaut que
l'ADR-008 a corrigé : afficher une valeur d'hier sans le dire.

**Aucune comparaison de périodes, ni en base ni à l'écran.** « Ce mois contre
le mois dernier » a été retiré du périmètre le 2026-08-28, sur décision
produit. L'exploitant lit les périodes successives sur l'histogramme ; un
écart chiffré entre deux d'entre elles n'apporte pas assez pour justifier
l'écran qu'il demanderait.

## Conséquences

Le tableau de bord du responsable et l'écran Activité du gestionnaire ont
enfin quelque chose à afficher qui ne soit pas l'instant présent.

L'écran Historique de l'agent, qui ne montrait que les sept derniers jours,
devient une vraie lecture de sa production.

Le coût de production par alvéole devient calculable : dépenses de la période
divisées par les alvéoles de la même période. C'est la règle fondatrice de
`CLAUDE.md`, et elle n'était pas atteignable avant.

**Le risque à surveiller** : quatre fonctions qui somment des tables
différentes peuvent diverger sur ce qu'elles considèrent comme « dans la
période ». Toutes emploient la même convention — borne de début incluse,
borne de fin incluse, sur la date métier (`collection_date`, `occurred_on`,
`incurred_on`) et jamais sur l'horodatage d'enregistrement. Un test le
vérifie sur les quatre.
