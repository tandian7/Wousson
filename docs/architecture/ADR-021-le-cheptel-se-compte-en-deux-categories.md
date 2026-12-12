# ADR-021 — Le cheptel se compte en deux catégories

**Statut** : acceptée
**Date** : 2026-09-21
**Portée** : modèle de données, indicateurs, aliment, dépenses, écrans de saisie
**Modifie** : [ADR-009](ADR-009-la-ferme-porte-le-cheptel.md) — la ferme reste
l'unité de gestion ; elle compte désormais deux populations
**Liée à** : [ADR-003](ADR-003-evenements-source-de-verite.md),
[ADR-010](ADR-010-suivi-par-periode.md),
[ADR-015](ADR-015-saisie-sans-limite-vers-le-passe.md),
[ADR-016](ADR-016-cloture-mensuelle.md),
[ADR-020](ADR-020-le-gestionnaire-absorbe-l-agent.md)

## Contexte

Le produit ne connaît qu'un seul cheptel par ferme. `livestock_events` ne
distingue que la nature du mouvement — arrivage, mortalité, réforme,
transfert — et `farm_populations` en fait la somme. Toute bête présente
compte pour une.

Une ferme guinéenne n'élève pas que des pondeuses. Elle achète des poussins
d'un jour, les élève dix-huit à vingt semaines, puis les met en ponte.
Pendant toute cette période, les poussins mangent, meurent, et coûtent — sans
pondre un seul œuf.

**Trois chiffres du produit deviennent faux dès qu'un poussin entre en base,
et aucun ne le dit.**

| Indicateur | Ce qu'il fait aujourd'hui | Ce qui arrive avec 500 poussins |
| --- | --- | --- |
| Taux de ponte | œufs ÷ effectif **total** | s'effondre de moitié sans qu'une seule pondeuse ait changé |
| Ratio d'aliment | aliment ÷ poules-jours **totales** | mélange 120 g/j de pondeuse et 45 g/j de poussin : ne veut plus rien dire |
| Coût par alvéole | toutes les dépenses de la ferme | impute l'élevage des poussins aux œufs qu'ils ne pondent pas |

Ce n'est pas une fonctionnalité qui manque, c'est une erreur de mesure qui
attend son déclencheur. Le taux de ponte est l'indicateur fondateur du
produit ; il est affiché sur l'accueil, et un éleveur qui le voit tomber de
60 % à 30 % le jour où il reçoit ses poussins n'a aucun moyen de comprendre
pourquoi.

Le taux de mortalité, lui, est déjà cassé pour un autre motif. Il se calcule
sur l'effectif **en début de période** : un lot de poussins arrivé le 5 du
mois donne un dénominateur nul, donc aucun taux, précisément le mois où la
mortalité est la plus forte.

## Décision

**Chaque événement de cheptel déclare la catégorie de l'animal qu'il
concerne : poussin ou pondeuse.**

```
organisation → ferme
                ├── événements de cheptel  → catégorie : chick | layer
                ├── collecte d'œufs         (une par jour, à l'échelle ferme)
                ├── mouvements de stock     → aliment rattaché à une catégorie
                └── dépenses et ventes      → dépense rattachée, ou commune
```

L'ADR-009 tient intégralement. **La catégorie n'est pas le lot qui revient.**
Un lot était un objet à créer, à nommer et à choisir avant la première
saisie ; la catégorie est un attribut de l'animal, posé sur un événement qui
existait déjà. Une ferme neuve reste utilisable dès sa création, et une ferme
qui n'élève pas de poussins ne voit jamais le mot.

### Deux catégories, pas trois

`public.livestock_category` ∈ `chick` / `layer`. Un type énuméré fixe, pas une
table par organisation comme `mortality_causes` : le vocabulaire local d'une
cause de mortalité n'entre dans aucun calcul, alors que la catégorie est le
dénominateur du taux de ponte. La laisser configurable, c'est laisser le
client casser ses propres indicateurs.

La phase **poulette** — de huit à dix-huit semaines, mange sans pondre — n'a
pas sa catégorie. Elle est comptée en poussin jusqu'à la mise en ponte.

C'est le point faible assumé de cette décision, et il faut le nommer : la
mortalité des poussins est la plus élevée des premières semaines, et y
agréger quatre mois de poulettes en baisse mécanique la sous-estime. En
contrepartie, l'économie reste lisible — ça produit, ou ça consomme sans
produire — et chaque catégorie supplémentaire ajoute une transition de plus à
saisir sur le terrain. Ajouter `pullet` restera possible par une migration,
sans toucher aux données existantes.

### La mise en ponte est un geste, jamais un âge

Un poussin ne devient pas pondeuse à une date calculée. Il le devient quand
l'éleveur le décide, et le nombre qui passe n'est pas celui qui est arrivé :
500 poussins à J0, 460 survivants à dix-huit semaines.

**Une mise en ponte produit une paire d'événements liés**, sur le modèle exact
de `record_farm_transfer` : une sortie côté poussins, une entrée côté
pondeuses, dans une seule instruction, sous un même `operation_id`. La somme
des bêtes est invariante ; seule la catégorie change.

La base refuse :

* une quantité supérieure aux poussins réellement présents, avec le chiffre
  dans le message — « la ferme ne compte que 312 poussins » ;
* une date future ([ADR-015](ADR-015-saisie-sans-limite-vers-le-passe.md)) ;
* une date dans un mois clôturé ([ADR-016](ADR-016-cloture-mensuelle.md)).

L'idempotence passe par `operation_id` : un double appui n'envoie pas 460
poules deux fois.

Un âge automatique aurait fait inventer une donnée par le système. Le vrai
début de ponte varie avec la race, l'alimentation et les pertes, et le jour de
la bascule le taux de ponte chuterait alors qu'aucune poule ne pond encore.
C'est l'[ADR-003](ADR-003-evenements-source-de-verite.md) qui tranche : un
effectif dérivé d'une règle d'âge n'est plus une somme d'événements, et il
change tout seul le jour où le seuil change.

L'arrivage direct de pondeuses reste possible. Une ferme qui achète des poules
déjà en ponte n'a aucune mise en ponte à saisir.

### Les indicateurs qui changent

| Indicateur | Nouvelle définition |
| --- | --- |
| **Taux de ponte** | œufs ÷ **pondeuses** présentes × 100 |
| **Taux de mortalité** | morts ÷ (effectif en début de période **+ entrées de la période**), par catégorie |
| **Ratio d'aliment** | par catégorie : l'aliment de cette catégorie ÷ les poules-jours de cette catégorie |
| **Coût par alvéole** | dépenses pondeuses + dépenses communes |
| **Coût d'élevage** | dépenses poussins, affiché à côté, jamais fondu dans l'alvéole |

Le dénominateur de la mortalité change **pour les deux catégories**, pas
seulement pour les poussins : deux formules pour un même taux divergeraient à
la première correction.

**Une collecte sans pondeuse déclarée s'enregistre quand même**, et l'écran
dit pourquoi le taux est vide : « aucune pondeuse déclarée à cette date ». La
refuser ferait perdre un comptage d'œufs réel à cause d'une saisie
administrative en retard — ce que l'ADR-015 rend justement rattrapable. Ne
rien dire violerait la huitième question du `CLAUDE.md` : l'écran doit le
dire, jamais faire semblant.

### L'aliment déclare ce qu'il nourrit

`inventory_items.livestock_category` est **obligatoire** sur tout article de
catégorie `feed`, avec sa propre ration. « Aliment démarrage » nourrit les
poussins à 45 g/j ; « aliment ponte » nourrit les pondeuses à 120 g/j.

La déduction automatique, l'autonomie du stock et la quantité suggérée à la
sortie multiplient cette ration par l'effectif **de cette catégorie seule**.
Sans quoi l'autonomie d'un sac d'aliment démarrage serait annoncée dix fois
trop courte, et l'alerte de réapprovisionnement se déclencherait à tort.

Un article partagé entre les deux catégories n'existe pas. L'éleveur qui donne
le même sac aux deux tient deux articles, donc deux stocks. Le coût de cette
rigidité est réel ; l'alternative l'était davantage : un aliment sans
catégorie n'est imputable à aucune, et vide de son sens le coût par alvéole.

### Une dépense commune reste commune

`expenses.livestock_category` est **nullable**. `null` signifie « commune à la
ferme » : l'électricité, le gardien, le transport ne se rattachent à aucune
catégorie, et forcer un choix obligerait le client à mentir une fois par
dépense.

**Aucune répartition n'est stockée.** Une ventilation au prorata écrite en
base serait un agrégat au sens de l'ADR-003 : fausse dès qu'une mortalité est
contre-passée, et invisiblement. Les trois chiffres s'affichent séparément —
direct poussins, direct pondeuses, commun — dans la liste des dépenses comme
dans le bilan mensuel. Le total ne change pas.

La colonne s'appelle `livestock_category` et non `category` : `expenses` porte
déjà une colonne `category` qui désigne la **nature** de la dépense (aliment,
santé, énergie…). Deux sens pour un nom serait un piège pour le prochain
lecteur.

### Le coût d'élevage n'est pas amorti

`production_cost_by_period` gagne une colonne `rearing_cost`. Le coût par
alvéole ne retient que les dépenses pondeuses et communes ; les dépenses
poussins sortent à côté.

Comptablement, le juste serait de transférer le coût d'élevage aux pondeuses à
la mise en ponte, puis de l'amortir sur le cycle de ponte. Cela demande une
comptabilité d'amortissement que le produit n'a pas. Un `TODO(PRODUCTION)`
renvoie ici, et les deux chiffres s'affichent toujours ensemble : un coût par
alvéole présenté seul laisserait croire que l'élevage est gratuit.

### Compatibilité des fonctions de lecture

`farm_population_at`, `livestock_by_period` et `feed_by_period` gagnent un
argument de catégorie **facultatif**. Sans argument, elles rendent le total,
exactement comme aujourd'hui.

C'est ce qui permet à cette décision de ne pas rouvrir les migrations déjà
appliquées. `farm_population_at` est appelée par `daily_laying_rates`,
`production_by_period`, `livestock_by_period` et `feed_by_period` : seuls les
appelants qui doivent changer changent.

La vue `farm_populations` gagne une ligne par catégorie ; `farm_totals` porte
le total, pour qu'un écran affiche les deux sans deux allers-retours.

Deux lectures en base perdent leur total implicite, et c'est voulu : le
transfert entre fermes et l'alerte de collecte manquante interrogeaient
`farm_populations` sans dire ce qu'elles comptaient. Le premier aurait laissé
envoyer des pondeuses depuis une ferme qui n'a que des poussins ; la seconde
aurait réclamé une collecte quotidienne à une poussinière. Toutes deux
nomment désormais leur catégorie.

La clôture mensuelle n'a rien à rattraper : elle ne lit aucun effectif et
`period_closures` ne stocke aucun agrégat. Elle verrouille, c'est tout.

### Une permission nouvelle, et une seule

`livestock.laying_start.create`, au **gestionnaire seul**.

Le responsable garde arrivage, réforme et transfert. La catégorie est un champ
de plus sur des gestes qui existaient, pas un droit de plus : lui retirer ce
qu'il utilise déjà serait un renversement de l'ADR-020, et cela aurait sa
propre ADR.

La mise en ponte reçoit une clé propre plutôt que de réutiliser
`livestock.mortality.create`, qui est déjà au gestionnaire seul. Deux gestes
sous une même clé bougeraient ensemble le jour où l'un des deux bouge, sans
qu'on l'ait voulu.

### Ce que les écrans montrent

L'écran Cheptel porte **deux cartes**, Poussins et Pondeuses, chacune avec son
effectif et son taux de mortalité. L'historique des mouvements, en dessous,
porte un filtre. L'éleveur veut ses deux chiffres d'un coup d'œil, pas
basculer entre deux vues.

L'accueil affiche **les pondeuses en chiffre principal**, les poussins en
second, et le total seulement si les deux existent. Le taux de ponte voisin ne
se rapporte qu'aux pondeuses ; un total en tête ferait croire à une
incohérence entre deux chiffres côte à côte.

À la saisie, **le sélecteur de catégorie n'apparaît que si la ferme compte des
poussins.** Une ferme qui n'élève que des pondeuses ne paie pas un choix de
plus à chaque mortalité saisie dans un poulailler, sur un téléphone tenu d'une
main. L'arrivage, lui, montre toujours le choix — c'est par là que les
poussins entrent.

## Conséquences

**Le cheptel existant est effacé et ressaisi.** Un script de
`supabase/tools/` supprime les `livestock_events` des fermes nommées en
argument, et **leurs `period_closures`** — sans quoi la ressaisie serait
refusée sur les mois clos, et on s'en apercevrait après la suppression. Les
collectes, les dépenses et les stocks ne sont pas touchés.

La migration, elle, classe les lignes existantes en `layer`. Non parce que
c'est la vérité, mais parce qu'une colonne `not null` exige une valeur et
qu'il n'en existe aucune de neutre : `null` ferait disparaître ces bêtes du
compte par catégorie. Ces lignes sont destinées à la purge ; aucun calcul ne
s'appuie sur ce classement.

C'est un choix qui n'est possible qu'aujourd'hui, parce qu'aucun client réel
n'a encore saisi de cheptel. Il ne se représentera pas.

**La purge n'est pas dans une migration.** Une migration qui supprime le
cheptel s'exécuterait aussi chez chaque futur client rejouant le schéma. Elle
vit dans un script, elle prend des fermes nommées, et elle ne s'exécute qu'au
moment de la ressaisie.

**Un ancien build casse dès que la migration est en ligne.** Il envoie ses
saisies de cheptel sans `category`, que la base exige désormais sans valeur
par défaut, et lit l'effectif avec une seule ligne là où la vue en rend une
par catégorie. Toute mortalité, tout arrivage, toute création d'aliment est
refusé jusqu'à la mise à jour. D'où le même ordre imposé que pour
l'[ADR-020](ADR-020-le-gestionnaire-absorbe-l-agent.md) : **`supabase db push`,
puis le nouveau build immédiatement après**, hors de l'heure de la collecte
du soir. Le Web suit au chargement suivant ; Android et iOS dépendent de la
publication en store. Aucune donnée n'est perdue, mais la saisie est bloquée
dans l'intervalle.

Une valeur par défaut `layer` aurait fait tenir l'ancien build. Elle a été
écartée : elle ferait entrer en base un choix que personne n'a fait, le jour
où un écran oublierait de le poser, et l'intervalle ne concerne qu'un
produit sans client réel.

**Une ferme sans poussins ne voit rien changer.** Pas de sélecteur, pas de
deuxième carte, un seul article d'aliment. Le coût de cette décision est payé
uniquement par ceux qui élèvent.

**Le taux de ponte devient interprétable.** C'est le gain réel : il ne se
rapporte plus qu'aux bêtes censées pondre, et l'âge du cheptel, déjà porté par
l'arrivage depuis l'ADR-009, l'explique.

**Deux gestes de plus pour un cycle complet.** Déclarer l'arrivage des
poussins, puis déclarer leur mise en ponte. C'est le prix minimal d'une
séparation qui ne s'invente pas : personne d'autre que l'éleveur ne sait
combien de poussins ont survécu jusqu'à la ponte.

## Hors périmètre, et assumé

**La vente de poussins.** `sale_type` ne connaît que `eggs`, `cull_hens` et
`other`. Une vente de poussins passe par `other`, et la sortie de cheptel par
une réforme. À rouvrir si le terrain le demande.

**L'alerte de mortalité anormale.** Une mortalité de poussins qui s'emballe
mérite une alerte, mais une alerte demande un seuil, et un seuil inventé
produit des avertissements que l'éleveur apprend à ignorer. À décider une fois
que des chiffres réels existent.

**L'amortissement du coût d'élevage**, décrit plus haut.

## Ce qui ferait revenir sur cette décision

Un client conduisant **plusieurs bandes de pondeuses en parallèle**, d'âges
différents, dans la même ferme. La catégorie ne le couvre pas : deux bandes de
pondeuses sont deux `layer`, et leur taux de ponte moyen masquerait les deux
réalités — exactement ce que l'ADR-009 avait déjà nommé comme sa propre perte.
Ce jour-là, la question est celle de la cohorte, pas celle de la catégorie, et
elle s'écrira à son tour.

## Amendement du 12 décembre 2026 : les pondeuses d’un jour

« Pondeuses présentes » se lit **à la date, événements du jour compris** :
arrivage, mise en ponte, mortalité, réforme et transfert de ce jour comptent ce
jour-là. Une seule définition, `layers_counted_on`, égale à
`farm_population_at(ferme, date, 'layer')`, sert au taux de ponte, à la lecture
par période, au formulaire de collecte et à la ration (ADR-047).

La migration `20261119160000`, écrite après l’essai du 18 novembre, retirait du
dénominateur les bêtes mises en ponte le jour même. Aucune ADR ne la portait.
La recette du 12 décembre a montré son coût : deux taux pour une même collecte,
87,6 % dans le formulaire et 96,8 % sur Ponte et l’accueil. Elle est remplacée
par `20261212170000`. Le prix, assumé : mettre des poussins en ponte après la
collecte du jour fait baisser le taux de ce jour.
