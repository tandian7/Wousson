# Design system

Design system centralisé. Aucune valeur visuelle codée en dur dans les pages. Les composants réutilisables sont créés avant de multiplier les composants spécifiques.

## Contenu obligatoire

Couleurs, typographies, espacements, radius, boutons, champs, tableaux, cartes, modales, badges, notifications, loaders, états vides, états d'erreur, composants de navigation.

## Palette

| Token | Valeur | Usage |
| --- | --- | --- |
| `blue.primary` | `#124483` | Couleur dominante : navigation, titres importants, boutons primaires, éléments actifs |
| `red.accent` | `#DA1F26` | Accent parcimonieux : actions importantes, alertes, erreurs |
| `white` | `#FFFFFF` | Fonds principaux et surfaces |
| `blue.light` | `#98C0F1` | Texte secondaire sur fond bleu, éléments inactifs |
| `blue.light.2` | `#C0D9F6` | Bordures, séparateurs sur fond bleu |
| `blue.lightest` | `#E9F1FC` | Arrière-plans secondaires, cartes, états sélectionnés |
| `red.light` | `#F0989B` | Bordures d'alerte |
| `red.light.2` | `#F6C1C2` | États associés au rouge |
| `red.lightest` | `#FCE9E9` | Arrière-plans d'alerte |

Aucune couleur arbitraire supplémentaire. Si un neutre est nécessaire pour l'accessibilité, utiliser un gris discret. Le rouge n'est jamais la couleur dominante. Contraste suffisant partout.

## Typographie

Affogato lorsque la police est disponible, sinon une sans-serif très proche en conservant exactement la hiérarchie.

Le repli est Plus Jakarta Sans, embarquée en quatre graisses : 400, 600, 700, 800. Aucune autre graisse n'est employée : une graisse absente est remplacée par sa voisine sans que rien ne le signale.

| Niveau | Taille | Graisse | Emploi |
| --- | --- | --- | --- |
| Donnée principale | 32 / 26 | 800 | Le nombre qu'on vient lire : effectif, œufs du jour, total dû |
| Titre de page | 22 | 700 | |
| Titre de section | 19 | 700 | |
| Sous-titre | 16 / 14 | 600 | Titre de carte, ligne principale d'une liste |
| Texte courant | 16 / 14 | 400 | |
| Information secondaire | 13 | 400 | Détail d'une ligne, aide sous un champ |
| Libellé, bouton | 14 / 13 / 12 | 600 | En casse normale, jamais en capitales espacées |

Rien sous 12 px : on lit en plein soleil, sur un téléphone d'entrée de gamme. Les chiffres sont à chasse fixe partout, pour que les colonnes de montants et d'effectifs s'alignent.

La source est `apps/app/lib/app/theme/wousson_typography.dart`.

## Style

Coins légèrement arrondis (6 px pour un contrôle, 8 px pour une carte, 12 px pour une feuille), espacements réguliers issus d'une échelle unique, ombres très discrètes, bordures fines, hiérarchie visuelle nette, beaucoup d'espace blanc.

À éviter : dégradés excessifs, surcharge visuelle, décorations sans fonction, icônes à trait épais.

## Composants et états

Chaque composant décline ses états : normal, survol, actif, désactivé, chargement, succès, erreur. Les états ne sont pas restylés page par page.

Tailles minimales : cible tactile 44 px sur mobile.

## Écriture de l'interface

Rédaction simple et sobre. Pas de tirets cadratins ni de flèches comme séparateurs décoratifs, pas d'explications évidentes, pas de texte qui répète ce que la mise en page dit déjà. Chaque élément affiché a une utilité claire.

Aucun symbole ne remplace un mot : ni flèche, ni tiret cadratin ou demi-cadratin, ni point médian, ni puce, ni coche, ni emoji. Une valeur absente se dit en toutes lettres (« Non calculé », « Non renseigné », « Aucun seuil »), jamais par un tiret. Deux informations se séparent par une virgule. Les guillemets « » restent : ils sont du français. `francais_correct_test.dart` échoue si l'un de ces symboles entre dans un texte affiché, dans l'application comme sur le site.

## Densité par plateforme

Un même composant s'adapte sans changer de sens : navigation basse sur mobile, navigation intermédiaire sur tablette, sidebar et contenu large sur desktop.
