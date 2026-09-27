# Design system

Design system centralisé. Aucune valeur visuelle codée en dur dans les pages. Les composants réutilisables sont créés avant de multiplier les composants spécifiques.

## Contenu obligatoire

Couleurs, typographies, espacements, radius, boutons, champs, tableaux, cartes, modales, badges, notifications, loaders, états vides, états d'erreur, composants de navigation.

## Palette

| Token | Valeur | Usage |
| --- | --- | --- |
| `blue.primary` | `#124483` | Couleur dominante : barre latérale, navigation, boutons primaires, éléments actifs, focus |
| `blue.light` | `#98C0F1` | Texte et icônes secondaires sur fond bleu. Jamais sur fond clair |
| `blue.lightest` | `#E9F1FC` | Arrière-plans secondaires, états sélectionnés |
| `background` | `#F4F7FB` | Fond des pages |
| `white` | `#FFFFFF` | Cartes, tableaux, champs, menus |
| `border` | `#E3E9F2` | Contours et séparateurs |
| `text.muted` | `#5B6B82` | Libellés, légendes, icônes inactives |
| `positive` | `#117A4E` | Hausse, succès, état favorable, entrée de cheptel |
| `accent` | `#F5B83D` | Mise en avant, attente |
| `red.accent` | `#C8323A` | Baisse, alertes, erreurs, actions destructrices |
| `red.light` | `#F2A4A6` | Bordures d'alerte |
| `red.light.2` | `#F8C9CA` | États associés au rouge |
| `red.lightest` | `#FDECEC` | Arrière-plans d'alerte |

`positive`, `accent` et le rouge ont chacun un fond très clair (`positiveLightest`, `accentLightest`, `redLightest`). Aucune couleur arbitraire supplémentaire : la source est `apps/app/lib/app/theme/wousson_colors.dart`. Le rouge n'est jamais la couleur dominante et n'entre jamais dans la marque.

Tout texte se lit à 4,5:1 au moins, sur chacun des fonds où il se pose. Le vert `#1FA971` et le rouge `#E5484D` de la maquette n'atteignaient que 3:1 et 3,9:1 : ils ont été foncés jusqu'au seuil. `test/app/theme/contrast_test.dart` échoue si une paire texte et fond redescend en dessous.

### Teintes fonctionnelles

Elles colorent l'accueil sans colorer une carte entière : pastilles d'icône, points, courbes, chiffres, zones internes. Jamais de bordure colorée, jamais de dégradé. Chaque teinte a une **marque** vive (icône, point, courbe, jamais de texte), une **encre** qui porte les chiffres, et un **fond** pâle.

| Sens | Marque | Encre | Fond |
| --- | --- | --- | --- |
| Information (`info`) | `#2563EB` | `#174F8F` | `#EAF2FF` |
| Progression (`growth`) | `#10B981` | `positive` `#117A4E` | `#ECFDF5` |
| Coût, attention (`cost`) | `#F59E0B` | `#B45309` | `#FFF7E8` |
| Problème (`problem`) | `#EF4444` | `redAccent` `#C8323A` | `#FEF2F2` |
| Catégorie secondaire (`secondary`) | `#8B5CF6` | `#6D28D9` | `#F5F3FF` |

Le vert, l'orange et le violet vifs tombent entre 2:1 et 4,2:1 sur blanc : ils ne portent donc jamais de texte, seule leur encre le fait.

## Typographie

Inter, pour tout le texte de l'application, embarquée en quatre graisses : 400, 500, 600, 700. Aucune autre graisse n'est employée : une graisse absente est remplacée par sa voisine sans que rien ne le signale.

Une seule exception : le mot « Wousson » du logo garde Plus Jakarta Sans en graisse 800, parce qu'il fait partie de la marque (`wousson-logo/README.md`). Seule cette graisse est embarquée, pour lui seul.

| Niveau | Taille | Graisse | Emploi |
| --- | --- | --- | --- |
| Donnée principale | 32 / 26 | 700 | Le nombre qu'on vient lire : effectif, œufs du jour, total dû |
| Titre de page | 22 | 700 | |
| Titre de section | 19 | 700 | |
| Sous-titre | 16 / 14 | 600 | Titre de carte, ligne principale d'une liste |
| Texte courant | 16 / 14 | 400 | |
| Information secondaire | 13 | 400 | Détail d'une ligne, aide sous un champ |
| Bouton | 14 | 600 | En casse normale, jamais en capitales espacées |
| Libellé | 13 / 12 | 500 | Au-dessus d'un chiffre, d'un champ, d'une colonne |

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
