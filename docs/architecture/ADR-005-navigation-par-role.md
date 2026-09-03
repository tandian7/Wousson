# ADR-005 : La navigation est composee par role, pas filtree par permission

* Statut : accepte
* Date : 2026-08-27
* Portee : navigation, interface, permissions

## Contexte

Jusqu'ici, la navigation etait **une liste unique filtree par permission** :
dix entrees declarees une fois, chaque role voyant celles qu'il a le droit de
voir. Simple, et verifiable d'un coup d'oeil.

Le resultat ne ressemblait a aucun produit utilisable :

| Role | Entrees obtenues |
| --- | --- |
| Admin Wousson | 3 |
| Responsable ferme | 9 |
| Gestionnaire ferme | 8 |
| Agent terrain | 5 |

Neuf entrees dans une barre basse de telephone Android d'entree de gamme, en
Guinee, tenu d'une main a 18 h dans un poulailler : c'est inutilisable. Et
surtout, le filtrage produit une navigation qui decrit **les droits** de
l'utilisateur au lieu de decrire **son travail**.

La specification produit demande quatre jeux de cinq onglets. Trois cas
montrent qu'aucun filtre ne peut les produire :

* **Finances** est un onglet unique chez le responsable, qui lit des
  resultats ; il se scinde en **Ventes** et **Depenses** chez le
  gestionnaire, qui execute deux gestes distincts a deux moments differents
  de la journee. Les permissions des deux roles sont pourtant identiques sur
  ce domaine.
* **Cheptel** designe l'effectif de la ferme et son cout chez le responsable,
  la declaration de mortalite chez l'agent terrain. Meme mot, meme permission
  de lecture, deux ecrans differents.
* **Aliment** chez l'agent terrain est un **Stocks** retreci a un article et
  a deux gestes.

Un ensemble filtre ne peut ni scinder, ni fusionner, ni retrecir. Il ne sait
qu'enlever.

## Decision

La navigation devient **une table declarative par role**. Chaque role possede
sa liste ordonnee d'onglets, dans `lib/app/shell/navigation_layout.dart`.

Chaque onglet continue de declarer la permission qui le conditionne, et reste
filtre par elle :

```
onglets affiches = disposition du role  ∩  permissions accordees
```

Les deux couches ont des roles distincts et non interchangeables :

* la **disposition** decide de la composition et de l'ordre ;
* la **matrice de permissions** decide de la visibilite.

Consequence directe : **une disposition ne peut jamais accorder plus que la
matrice**. Ajouter un onglet Finances a l'agent terrain ne lui ouvrirait
rien ; l'onglet disparaitrait, faute de `finance.read`. C'est verifie par
test, role par role, onglet par onglet.

L'ecran d'accueil devient le **premier onglet de la disposition**, et non
plus la premiere entree accessible d'une liste globale.

### Ce n'est pas le `if (user.role == '...')` interdit

CLAUDE.md interdit « `if (user.role == '...')` disperse dans le code ». Le mot
qui compte est *disperse*. Une table unique, declarative, lue a un seul
endroit, est exactement la discipline deja retenue pour `PermissionMatrix` :
le role y est nomme une fois, dans la structure de donnees, jamais dans une
condition au fil du code.

La regle reste donc : **aucun ecran, aucun widget, aucun repository ne teste
un role.** Ils demandent une permission. Seule la composition de la barre de
navigation connait les roles, parce que la composition d'une barre de
navigation est precisement ce qui differe d'un metier a l'autre.

### Dispositions retenues

| | 1 | 2 | 3 | 4 | 5 |
| --- | --- | --- | --- | --- | --- |
| Agent terrain | Collecte | Aliment | Historique | Compte | |
| Gestionnaire | Activite | Stocks | Ventes | Depenses | Compte |
| Responsable | Effectif | Finances | Production | Compte | |
| Admin Wousson | Clients | Paiement | Support | Compte | |

Le dernier onglet est **toujours le compte**, pour tout le monde. C'est le
seul repere commun entre un ouvrier et un proprietaire.

Quatre ou cinq onglets, jamais plus. Le nombre n'est pas une regle : c'est ce
que le travail QUOTIDIEN du role exige. Ce qu'il fait rarement descend dans
« Autres fonctionnalites », sur sa fiche Compte — le detail du cheptel pour un
responsable, l'ouverture d'une ferme pour la plateforme. Cinq est un plafond,
impose par la largeur d'une barre de telephone, pas un objectif.

L'agent terrain ouvre sur **Collecte**, pas sur un tableau de bord : a 18 h,
il a une seule chose a faire.

*Le responsable ouvrait sur **Accueil**, un tableau de bord melangeant les
quatre dimensions. Sa barre a ete recomposee depuis en trois questions —
**Effectif**, **Finances**, **Production** — posees dans l'ordre ou un
exploitant s'inquiete : un cheptel qui fond invalide tout ce qui suit.
« Accueil » a ensuite ete **supprime**, avec son ecran : personne n'allait
chercher la vue melangee une fois que chaque onglet repondait a une
question. Voir aussi
[ADR-011](ADR-011-le-responsable-saisit-la-collecte.md), qui donne a l'onglet
Production la saisie de la collecte.*

### Un libelle d'onglet tient en dix caracteres

Le rail compact d'une tablette est le point le plus etroit de l'application :
environ dix caracteres avant coupure. « Organisations » en fait treize, et
debordait.

La regle retenue : **raccourcir le mot, pas elargir la barre.** C'est le
telephone qui commande. « Organisations » est devenu **Clients** — accessoirement
le mot que l'equipe emploie vraiment — et « Abonnements » est devenu
**Paiement**. Le vocabulaire du domaine ne change pas pour autant : le schema
et `docs/finance-billing.md` disent toujours « abonnement ». C'est le libelle
de barre qui plie, parce que c'est lui qui manque de place.

La table reste `organizations` et la route `/organizations` : le vocabulaire
de l'interface n'a pas a copier celui du schema.

La contrainte ne vaut que pour les onglets. « Utilisateurs et invitations »
fait vingt-sept caracteres et se porte tres bien : c'est une ligne de liste
sur la fiche Compte, pas une case de barre. Deux tests encadrent cela — l'un
plafonne les libelles d'onglet, l'autre verifie que le plafond ne s'est pas
etendu au reste par exces de zele.

### Deux badges, pas trois

Un compteur n'apparait que sur deux onglets :

* **Compte** chez l'agent terrain : saisies en attente d'envoi ;
* **Activite** chez le gestionnaire : alertes ouvertes.

Un badge partout ne signale plus rien. Le badge est donc une propriete de
l'onglet dans la disposition, pas un comportement global de la coquille.

### Un seul chemin vers chaque chose

Il n'y a **aucun menu de compte dans la barre haute**. Le role, le profil et
la deconnexion vivent dans l'onglet Compte, et nulle part ailleurs. Deux
portes vers la meme piece obligent l'utilisateur a choisir entre elles, sans
jamais savoir si elles menent au meme endroit.

La barre haute ne conserve que le selecteur de ferme, et seulement pour qui
en a plusieurs. Ce n'est pas une action de compte mais un changement de
perimetre de lecture.

*Elle portait aussi un temoin de synchronisation, retire avec la file locale
([ADR-008](ADR-008-supabase-source-unique.md)) : il n'y a plus rien qui
attende d'etre envoye.*

Consequence : **les quatre profils ont un onglet Compte**, l'equipe plateforme
comprise. C'est son seul chemin de deconnexion.

### Les actes de structure ne sont pas des onglets

Ouvrir une ferme, ouvrir un compte : ce sont des actes rares, poses une fois
puis oublies. Ils encombrent une barre parcourue chaque jour.

`/farms` et `/users` ont donc quitte la barre de l'administrateur plateforme.
Tous deux restent atteignables depuis « Autres fonctionnalites », et **aucune
permission n'a ete retiree** : `farms.create` et `users.manage` restent
accordees, PostgreSQL autorise toujours ces operations.

*C'etait `/livestock` qui illustrait ce point pour le responsable. Il est
depuis remonte en premier onglet sous le nom **Effectif** : un cheptel n'est
pas un acte de structure, c'est la question qu'il se pose chaque matin. C'est
`/farms` qui porte l'exemple pour lui — il possede `farms.create`, et ouvrir
une ferme reste un acte rare.*

**Ne pas confondre avec une SUPPRESSION.** Retirer un ecran de la barre le
laisse atteignable ailleurs ; supprimer sa route le retire du produit. Trois
entrees ont ete supprimees ainsi — « Accueil » (`/dashboard`), « Indicateurs »
(`/reports`) et « Reformes » (`/culling`) — et leurs routes avec elles. Le
test « aucune route ne reste injoignable » l'impose : une route que plus rien
n'atteint est du code mort, et le laisser en place ferait croire a un chemin
qui n'existe pas. **Aucune permission n'a bouge pour autant** :
`reports.read` et `livestock.movement.create` restent accordees, et
PostgreSQL autorise toujours les operations correspondantes.

C'est la difference entre les deux couches, illustree : **retirer un onglet ne
retire rien**. Si cela avait suffi a retirer l'acces, la navigation serait
devenue une couche de securite, ce qu'elle n'est pas. Un test fixe ce point,
pour qu'un futur nettoyage n'« aligne » pas la matrice sur la barre en
supprimant un droit reel.

### L'ecran Compte a la meme structure pour tous

Cinq onglets ne couvrent pas un metier entier. Ce qui deborde doit avoir un
chemin, sinon une permission accordee devient invisible : l'utilisateur y a
droit, PostgreSQL l'autorise, et l'interface ne le propose nulle part.

L'ecran Compte est donc identique d'un profil a l'autre, dans cet ordre :

| | Contenu | Varie selon le role ? |
| --- | --- | --- |
| 1 | Nom, adresse, role | non |
| 2 | **Autres fonctionnalites** | **oui** |
| 3 | Guide d'utilisation, centre d'aide | non |
| 4 | Parametres | non |
| 5 | A propos, informations legales, notes de plateforme | non |
| 6 | Deconnexion | non |
| 7 | Version de l'application | non |

Le bloc 2 est le complement exact de la barre d'onglets. Il est declare par
role dans `RoleExtras` et filtre par les permissions, exactement comme les
onglets. Une section vide ne s'affiche pas : mieux vaut rien qu'un titre suivi
du neant.

Ces listes sont **declarees, pas deduites des permissions**. Un agent terrain
possede `inventory.read` parce qu'il doit voir le stock qu'il entame ; cela ne
lui donne pas droit a un ecran Stocks complet. Lire n'est pas disposer d'une
entree de menu.

### La surface de navigation est verifiee par liste explicite

`test/app/navigation_layout_test.dart` enumere, role par role, tout ce qui est
atteignable depuis l'interface. C'est volontairement du par coeur : un ecran
qui quitte la navigation quitte aussi cette liste, donc apparait dans le diff.

Un onglet en trop se voit a l'ecran. **Un chemin perdu ne se voit jamais** —
c'est exactement ce qui est arrive a l'ecran Utilisateurs quand son onglet a
quitte la barre de l'administrateur.

La formulation plus ambitieuse — « toute route permise a une entree » — a ete
essayee puis abandonnee : elle est fausse. `/collection` et `/production`
lisent la meme donnee, presentee pour deux metiers differents ; un responsable
n'a pas besoin des deux.

## Consequences

**Ce que cela coute.** Quatre listes a tenir au lieu d'une. Ajouter un ecran
ne le rend plus visible automatiquement : il faut decider a quel role il
appartient. C'est le prix a payer, et c'est aussi le benefice : la question
« qui a besoin de cet ecran ? » devient obligatoire au lieu d'etre eludee.

**Ce que cela ne change pas.** Rien de la securite. Les politiques RLS sont
inchangees, la matrice de permissions est inchangee, et le controle de parite
`supabase/tests/permission-parity.mjs` continue de comparer la matrice Dart
aux policies PostgreSQL. Un onglet reste un element d'interface : s'il
s'affichait a tort, PostgreSQL refuserait quand meme les donnees.

**Ce qui est verifie automatiquement.** Quatre proprietes, dans
`test/app/navigation_layout_test.dart` :

1. chaque role obtient le nombre d'onglets attendu, et jamais plus de
   cinq ;
2. aucun onglet n'exige une permission que son role n'a pas — donc aucune
   disposition ne promet un ecran vide ;
3. le DERNIER onglet est le compte, pour les quatre profils ;
4. tout ecran retire d'une barre garde sa permission et reste atteignable.

La propriete 2 est la plus importante : c'est elle qui garantit que les deux
couches ne peuvent pas diverger en silence, comme le fait deja le controle de
parite entre Dart et PostgreSQL.

## Alternatives ecartees

**Garder la liste filtree en la reduisant a cinq entrees communes.** Aucun
jeu de cinq entrees ne convient aux quatre roles : l'agent terrain n'a que
faire d'un tableau de bord, le responsable n'a que faire d'un onglet Aliment.
Le compromis produirait une navigation mediocre pour tout le monde.

**Rendre les onglets configurables par organisation.** Une flexibilite que
personne n'a demandee, au prix d'un etat supplementaire a stocker, a lire au
demarrage et a tester. A reconsiderer seulement si un client l'exige.
