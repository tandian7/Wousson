# Composants partages

Bibliotheque de base du design system. `docs/design-system.md` :

> Aucune valeur visuelle codee en dur dans les pages. Les composants
> reutilisables sont crees avant de multiplier les composants specifiques.

Un ecran choisit un composant et un etat. Il ne restyle jamais.

## Inventaire

| Composant | Emploi | Etats |
| --- | --- | --- |
| `WoussonButton` | `.primary`, `.secondary`, `.action` | normal, survol, actif, desactive, chargement |
| `WoussonTextField` | saisie, dont `.number` et `.search` | normal, desactive, aide, succes, erreur |
| `WoussonCard` | un bloc qui se lit seul : un total, un formulaire | neutre, selectionne, alerte, cliquable |
| `WoussonListRow` | une ligne d'une liste d'enregistrements | lecture seule, cliquable |
| `WoussonBadge` | qualifier un etat | neutre, positif, en attente, critique |
| `WoussonProgressBar` | progression connue ou non | neutre, critique |
| `WoussonNotification` | message persistant | info, succes, avertissement, erreur |
| `WoussonLoader` | attente | plein ecran, `.inline` |
| `WoussonEmptyState` | rien a afficher | avec ou sans action |
| `WoussonErrorState` | echec pleine page | general, `.offline` |
| `WoussonCounter` | saisie de terrain sans clavier | cibles de 56 px, bornes |
| `WoussonDateField` | le jour de ce qu on saisit | passe ouvert, jamais demain |
| `WoussonUnitField` | choisir une unite de mesure | liste proposee, valeur hors liste conservee |
| `WoussonFilterBar` | filtres fixes en haut d un ecran, `WoussonFilterPill` par filtre | par defaut, actif ; croix de remise a zero si un filtre est actif |
| `WoussonSiteLink` | ouvrir une page du site public | normal, en cours, echec |
| `WoussonLanguageMenu` | changer de langue avant la connexion | coin des ecrans d accueil, jamais dans l application connectee |
| `WoussonIcon` | l’icône métier d’une fonction (`WoussonGlyph`), la même au menu, sur une carte ou une alerte | taille et couleur du contexte ; détails évidés, lisibles sur tout fond |
| `WoussonLogo` | la marque | voir `brand/` |

## Regles portees par le code

**Le rouge est un accent.** Seuls `WoussonButton.action`, le ton
`critical` d'un badge et le ton `error` d'une notification l'emploient. Un
test verifie qu'un seul des trois types de bouton a un fond rouge.

**Une liste d'enregistrements n'est pas une suite de cartes.** Collectes,
ventes, depenses, membres, fermes, alertes : `WoussonListRow`, des lignes
separees par un filet. La carte reste aux blocs qui se lisent seuls.

**Cible tactile de 44 px.** Imposee par le theme, pas repetee ecran par
ecran. On saisit debout dans le poulailler, parfois avec des gants.

**Aucune marque dans un etat vide, un loader ou une notification.**
`wousson-logo/README.md` reserve le logo aux emplacements ou il a un role.

**Un bouton en chargement n'est plus actionnable** et garde sa taille. Un
bouton encore cliquable pendant l'envoi produit des doublons ; un bouton
qui retrecit deplace ce qui l'entoure.

**Une notification est une region vivante** pour les lecteurs d'ecran. Un
conflit de synchronisation doit etre annonce, pas seulement colore.

**Le detail technique d'une erreur est replie.** L'exploitant n'a pas a
lire une trace d'exception ; le support en a besoin.

## Ajouter un composant

1. Le placer ici, pas dans une feature.
2. N'employer que les tokens de `app/theme/`. Si une valeur manque, on
   ajoute un token, on ne l'ecrit pas sur place.
3. Decliner ses etats des le depart, pas au premier ecran qui en a besoin.
4. Ecrire ses tests dans `test/shared/widgets/design_system_test.dart`.
