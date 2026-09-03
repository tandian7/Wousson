# ADR-011 : Le responsable saisit la collecte, il ne la corrige pas

* Statut : **abandonne**
* Date : 2026-08-30
* Portee : permissions, RLS, navigation, interface du responsable

> **Cette decision a ete abandonnee le jour meme, avant d'etre poussee en
> base.** La migration correspondante n'a jamais ete appliquee et a ete
> retiree ; `production.create` n'a jamais quitte le seul agent terrain
> dans PostgreSQL.
>
> Le raisonnement ci-dessous reste ecrit parce qu'il est le meilleur point
> de depart le jour ou la question se rouvrira -- et elle se rouvrira : le
> probleme qu'il decrit est reel. Une ferme dont l'agent manque un soir
> perd toujours sa journee, et une periode a zero qui devrait valoir autre
> chose reste une donnee fausse.
>
> Ce qui a ete retenu, finalement : **compter les oeufs est le geste de
> l'agent, et le partager rend indiscernable qui a reellement compte.**
> L'attribution l'a emporte sur le rattrapage. Un futur retour devra
> proposer autre chose qu'un droit partage -- une saisie de secours tracee
> a part, par exemple, qui figurait deja parmi les alternatives ecartees
> ci-dessous.

## Contexte

La migration `separer_les_roles` (2026-08-27) avait reserve l'insertion d'une
collecte au seul `field_agent`. Elle nommait elle-meme le prix a payer :

> si l'agent est absent, personne ne peut enregistrer la collecte du soir.
> C'est le prix de la certitude sur l'origine d'une saisie, et c'est une
> decision produit assumee.

Ce prix s'est revele trop eleve. Une ferme guineenne de dix a quinze mille
pondeuses n'a souvent qu'un seul agent. Sa maladie, son deplacement, un
telephone dechargee, et la journee est perdue -- definitivement, puisque la
correction ne cree rien.

Le cout ne s'arrete pas a la journee manquante. `docs/indicateurs.md` pose
qu'une periode sans donnee **existe et vaut zero**. C'est juste quand la
ferme n'a rien produit ; c'est faux quand personne n'a pu compter. Les deux
cas sont indistinguables au tableau, et le second contamine tout ce qui en
derive : taux de ponte de la semaine, cout par alveole, marge du mois.

Autrement dit : la regle protegeait la certitude sur l'AUTEUR d'une saisie,
en acceptant l'incertitude sur la REALITE de la production. C'est le mauvais
arbitrage -- l'exactitude des donnees est la premiere priorite de
`CLAUDE.md`, l'attribution vient plus loin.

## Decision

**`production.create` est accorde au `farm_manager`. `production.update` ne
l'est pas.**

| | `field_agent` | `farm_operator` | `farm_manager` |
| --- | --- | --- | --- |
| `production.read` | oui | oui | oui |
| `production.create` | oui | non | **oui** |
| `production.update` | oui | non | non |

La policy `egg_collections_insert` accepte desormais les deux roles ; la
policy `egg_collections_update` reste au seul `field_agent`, inchangee.

### La correction est ce qui tient l'audit

C'est la moitie qui compte de cette decision.

Ouvrir la saisie ajoute une ligne. Ouvrir la correction permettrait d'en
**reecrire** une, et la seule trace de ce que l'agent a reellement vu
deviendrait effacable par son superieur. La question « qui a compte ces
oeufs » cesserait d'avoir une reponse.

Un responsable ne peut donc pas rectifier une collecte -- pas meme la
sienne. La policy ne regarde pas `created_by` : elle refuse le role. Une
exception « seulement les miennes » rouvrirait exactement le trou qu'on
ferme ici, puisqu'il suffirait de saisir pour pouvoir reecrire.

**Consequence a connaitre :** un responsable qui se trompe en saisissant
doit demander la correction a son agent. C'est assume. La saisie de secours
est un depannage, pas un second poste de saisie.

### Ce qui distingue encore les deux auteurs

Rien n'est perdu du cote tracabilite :

| | |
| --- | --- |
| `created_by` | l'auteur reel de la ligne, jamais devinable |
| `audit_log` | l'insertion y est tracee comme toute ecriture |
| `operation_id` | l'idempotence, inchangee |

Ce qui change, c'est qu'on ne peut plus deduire l'auteur du seul fait
qu'une collecte existe. Il faut lire la colonne. C'est un cout de lecture,
pas une perte d'information.

### La contrainte d'unicite n'est pas touchee

`egg_collections_one_per_day` reste en place. Si l'agent a deja saisi, la
tentative du responsable est refusee par la contrainte -- pas par la policy.
C'est une distinction qui compte pour l'interface : le message a afficher
n'est pas « vous n'avez pas le droit » mais « la journee est deja
enregistree ».

## Consequences sur la navigation

L'onglet Production du responsable porte la saisie. Il ne la **reimplemente
pas** : le bouton mene a `/collection`, l'ecran de l'agent -- compteurs a
gros boutons, rattrapage de journee, contrainte d'unicite. Deux formulaires
vers la table la plus critique du produit donneraient deux endroits ou
corriger le meme defaut.

`/collection` devient donc atteignable par le responsable, et apparait dans
ses « Autres fonctionnalites ». Aucun ecran n'a ete duplique.

## Ce qui est verifie automatiquement

| Ou | Quoi |
| --- | --- |
| `permission-parity.mjs` | la matrice Dart et les policies disent la meme chose, role par role |
| `operator-writes.test.mjs` | le responsable insere, ne reecrit pas, ne supprime pas |
| `access_control_test.dart` | `production.create` accorde, `production.update` refuse |

Le controle de parite est celui qui compte : il a EFFECTIVEMENT signale la
divergence entre la matrice Dart modifiee et la base pas encore migree. Il
fait son travail.

## Alternatives ecartees

**Une saisie de secours tracee a part**, avec un motif obligatoire et une
colonne distinguant le depannage de la saisie normale. Plus honnete sur le
papier, mais elle ajoute une colonne, une contrainte et un champ de
formulaire pour une information que `created_by` porte deja. Le role de
l'auteur se lit en joignant `organization_members` -- il n'y a rien a
stocker de plus.

**Ouvrir aussi `production.update` au responsable**, pour qu'il puisse
corriger sa propre saisie. Ecarte : voir plus haut. C'est precisement ce
que cette ADR refuse.

**Laisser la regle en l'etat et compter sur un second agent.** Ecarte : le
produit ne peut pas exiger d'une ferme qu'elle embauche pour que ses
chiffres soient justes.
