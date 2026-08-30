# ADR-007 : Deux presentations de la navigation, un seul registre

* Statut : accepte
* Date : 2026-08-27
* Portee : navigation, interface, responsive

## Contexte

L'ADR-005 plafonne la navigation a cinq entrees par role, et donne sa
raison : « une barre basse de telephone n'en tient pas plus ». Ce plafond est
une contrainte de **largeur**, pas de metier.

Sur un ecran de 1400 px, il produit exactement le defaut que
`docs/architecture.md` interdit :

> Flutter Web est une veritable application desktop et tablette, pas une
> application mobile agrandie.

Quatre onglets et une colonne de contenu centree sur un ecran large, c'est
une application mobile agrandie. Le responsable qui consulte ses marges au
bureau devrait voir son metier organise devant lui, pas naviguer comme dans
un poulailler.

## Decision

**Une seule declaration, deux presentations.** La largeur disponible choisit
laquelle.

| Largeur | Presentation |
| --- | --- |
| >= 1200 px | Sidebar verticale, groupes metier deployes |
| 900 - 1199 px | Rail lateral compact, icones |
| < 900 px | Barre basse, telephone |

Le critere est **la largeur, jamais la plateforme**. Pas de `kIsWeb` : une
tablette Android en paysage merite la sidebar, une fenetre de navigateur
reduite merite la barre basse. C'est ce que fait deja `WoussonLayout`, dont
les seuils passent de 600/1024 a 900/1200.

### Ce qui ne change pas

**Le registre de routes.** `shell_routes.dart` reste la seule declaration
d'un ecran, de son titre et de sa permission. La sidebar n'y ajoute rien.

**Le filtrage.** Une entree s'affiche si `access.can(route.permission)`, quel
que soit l'ecran. Il n'y a pas de systeme de permissions Web.

**La protection.** Une route non autorisee n'apparait pas, et la redirection
du routeur la refuse aussi par URL directe. RLS refuse les donnees. Trois
couches, inchangees.

**Le metier.** Les memes ecrans, les memes depots, la meme file hors ligne.
Rien n'est duplique entre Web et mobile : seule la coquille change.

### Ce qui est ajoute : les groupes metier

La sidebar organise les routes par domaine — cheptel, production, stocks,
finances. Ces groupes sont declares une fois dans `navigation_layout.dart`,
a cote des dispositions par role.

Un groupe vide ne s'affiche pas. Un utilisateur dont aucune route du groupe
Finances n'est autorisee ne voit pas le titre « FINANCES » suivi de rien.

**Les groupes ne remplacent pas les onglets.** Sur telephone, la disposition
par role de l'ADR-005 continue de decider. Les deux repondent a deux
questions differentes :

* les onglets : *que fait cette personne chaque jour ?* — quatre ou cinq
  gestes, dans l'ordre de sa journee ;
* les groupes : *de quoi se compose le produit ?* — l'inventaire complet,
  range par domaine.

Un agent terrain ouvre l'application sur Collecte parce que c'est son geste
de 18 h. Un responsable devant un ecran large veut voir l'ensemble.

### La sidebar se replie

Un bouton reduit la sidebar a ses icones. Le choix est memorise localement,
comme la ferme de travail : c'est une preference d'appareil, pas une donnee
metier.

Repliee, elle garde les memes entrees dans le meme ordre. Une navigation
dont le contenu change quand on la reduit oblige a la rouvrir pour retrouver
ses reperes.

### La ferme de travail reste visible

`docs/roles-access.md` : « le role seul ne determine pas l'acces, le
perimetre compte aussi ». Sur un ecran large, le selecteur de ferme reste en
tete de sidebar, toujours lisible — un responsable qui gere Coyah et Kindia
doit voir laquelle il regarde sans avoir a le deviner des donnees.

## Consequences

**Trois mises en page a tenir au lieu de deux.** Le cout est reel. Il est
compense par le fait qu'elles lisent toutes le meme registre : ajouter un
ecran ne demande de toucher aucune des trois.

**Les seuils changent pour tout le monde.** `WoussonLayout` a deux
consommateurs, la coquille et l'ecran de connexion. Passer le seuil desktop
de 1024 a 1200 px signifie qu'une tablette de 1024 px voit desormais le rail
compact et non la sidebar. C'est voulu : une sidebar deployee a 1024 px
laisse trop peu de place au contenu.

**Ce qui est verifie automatiquement** — `test/app/` :

1. a 1400 px la sidebar apparait, a 1000 px le rail, a 390 px la barre ;
2. la sidebar n'affiche que des routes autorisees, role par role ;
3. un groupe sans route autorisee ne s'affiche pas du tout ;
4. le nombre d'entrees offertes ne change pas avec la largeur — seule la
   presentation change, jamais le metier.

La quatrieme est la plus importante : c'est elle qui empeche la sidebar de
devenir un second systeme de navigation avec ses propres droits.

## Alternatives ecartees

**Une application Web separee.** Duplication du metier, deux fois les tests,
deux fois les regressions. `docs/architecture.md` l'interdit nommement.

**Detecter `kIsWeb`.** Une fenetre de navigateur reduite a 400 px aurait une
sidebar inutilisable, et une tablette Android n'y aurait jamais droit. La
largeur disponible est le seul critere honnete.

**Deployer simplement les cinq onglets en sidebar.** Cinq entrees dans 260 px
de large laisse la sidebar aux trois quarts vide, sans rien apporter par
rapport au rail actuel. Ce qui manque sur grand ecran n'est pas de la place
pour les memes entrees, c'est l'acces au reste du produit.
