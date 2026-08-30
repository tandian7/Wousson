# ADR-009 — La ferme porte le cheptel : ni lot, ni bâtiment

**Statut** : accepté
**Date** : 2026-08-28
**Portée** : modèle de données, RLS, écrans de saisie, indicateurs
**Modifie** : [ADR-003](ADR-003-evenements-source-de-verite.md) — le principe
événementiel est conservé, seul son porteur change

## Contexte

Le modèle posé au départ empilait quatre niveaux :

```
organisation → ferme → bâtiment (poulailler) → lot (bande de poules)
```

Le **lot** portait tout : l'effectif, les mortalités, les arrivages, la
collecte d'œufs, le taux de ponte. Le **bâtiment** existait pour situer le
lot.

Confrontation au terrain : cette hiérarchie ne correspond pas à la façon dont
une ferme avicole se tient en Guinée. L'éleveur ne pense pas « le lot
PONDEUSE-01 du poulailler 2 ». Il pense « ma ferme », et il compte ses poules
et ses œufs à cette échelle.

Le coût de l'écart n'était pas théorique. Pour saisir une collecte, l'agent
devait d'abord choisir un lot — un objet dont il ne parle pas. Pour ouvrir
une ferme, il fallait créer une ferme, puis un bâtiment, puis un lot, avant
qu'un seul œuf puisse être enregistré. Trois abstractions avant la première
donnée utile.

## Décision

**La ferme est l'unité de gestion. Elle porte l'effectif et la production.**

```
organisation → ferme
                ├── événements de cheptel  (arrivage, mortalité, réforme)
                ├── collecte d'œufs         (une par jour)
                ├── mouvements de stock
                └── dépenses et ventes
```

Disparaissent complètement du produit — code, base, interface, documentation :

| Objet | Devient |
| --- | --- |
| `flocks` | rien |
| `flock_events` | `livestock_events`, rattachés à la ferme |
| `houses` | rien |
| `flock_populations` | `farm_populations` |
| `flock_population_at()` | `farm_population_at()` |
| `daily_laying_rates` (par lot) | `daily_laying_rates` (par ferme) |
| permissions `flocks.*`, `houses.*` | retirées |
| écran « Lots », écran « Bâtiments » | retirés |

Le transfert entre lots disparaît avec eux. Un mouvement de poules entre deux
fermes reste possible : c'est une sortie d'un côté et une entrée de l'autre,
et les types `transfer_in` / `transfer_out` sont conservés pour cela, la
contrepartie désignant désormais une **ferme**.

## Ce qui ne change pas

**Les événements restent la source de vérité.** L'ADR-003 tient : aucun
effectif n'est stocké. Ce qui change, c'est la clé de regroupement — on somme
par ferme au lieu de sommer par lot.

```
effectif de la ferme = arrivages + entrées de transfert
                     − mortalités − réformes − sorties de transfert
```

**La règle « une collecte par jour »** devient `unique (farm_id,
collection_date)`. Elle était déjà la bonne règle ; elle change simplement de
porteur, et se renforce : il n'y a plus qu'une seule collecte par jour pour
toute la ferme, ce qui est exactement ce que l'agent ramasse.

**L'isolation multi-tenant** (ADR-002) est inchangée. Elle se simplifie même :
les clés étrangères à trois colonnes qui garantissaient « le lot appartient
bien à cette ferme » n'ont plus d'objet, puisqu'il n'y a plus de niveau
intermédiaire à faire correspondre.

## Conséquences

**Ce qu'on gagne.**

Une ferme est utilisable dès sa création. L'administrateur Wousson ouvre
l'organisation et la ferme, le responsable déclare l'effectif de départ, et
l'agent peut compter le soir même. Il n'y a plus rien à configurer entre les
deux.

L'écran de collecte perd son sélecteur. Sur un téléphone d'entrée de gamme
tenu d'une main dans un poulailler, c'est un geste de moins et une erreur de
moins.

Le schéma perd deux tables, six politiques RLS, quatre contraintes à trois
colonnes et cinq permissions. Ce qui reste dit ce que la ferme fait
réellement.

**Ce qu'on perd, et il faut le nommer.**

On ne peut plus comparer deux poulaillers d'une même ferme, ni suivre une
bande de poules de sa mise en place à sa réforme. Le taux de ponte est celui
de la ferme entière : si une ferme mélange des poules de 25 et de 70
semaines, la moyenne masque les deux réalités.

C'est un choix assumé au bénéfice de l'usage courant. Une ferme guinéenne
type conduit une seule bande à la fois ; l'agrégat ferme et l'agrégat lot y
disent la même chose. Le jour où un client conduit plusieurs bandes en
parallèle, on rouvrira la question — et ce sera un ADR, pas une colonne
ajoutée en passant.

**Sur les données existantes.**

La base ne contient à ce jour que les données de démonstration semées par
`supabase/tools/demo-data.mjs`. La migration réécrit les événements et les
collectes en les rattachant à la ferme de leur lot, puis supprime les lots et
les bâtiments. Aucune donnée client n'existe encore : c'est précisément le
moment où cette décision coûte le moins.

## L'âge du cheptel

Le lot portait `hatch_date`, et c'est par elle qu'on interprétait un taux de
ponte : 60 % à 25 semaines est faible, à 75 semaines c'est normal.

Cette information ne se perd pas. Elle se déplace sur l'**arrivage** : un
événement `arrival` porte désormais la date d'éclosion et la race des poules
mises en place. L'âge du cheptel se lit sur l'arrivage initial de la ferme,
qui est déjà l'événement fondateur au sens de l'ADR-003.
