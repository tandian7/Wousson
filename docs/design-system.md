# Design system

Design system centralisé. Aucune valeur visuelle codée en dur dans les pages. Les composants réutilisables sont créés avant de multiplier les composants spécifiques.

## Contenu obligatoire

Couleurs, typographies, espacements, radius, boutons, champs, tableaux, cartes, modales, badges, notifications, loaders, états vides, états d'erreur, composants de navigation.

## Palette

| Token | Valeur | Usage |
| --- | --- | --- |
| `blue.primary` | `#124483` | Couleur dominante : barre latérale, navigation, boutons primaires, éléments actifs, focus |
| `blue.light` | `#98C0F1` | Texte et icônes secondaires sur fond bleu. Jamais sur fond clair |
| `blue.lightest` | `#E9F1FC` | Texte sur la barre latérale bleue, survol d'un contrôle. Jamais le fond d'un état durable |
| `background` | `#F4F7FB` | Fond des pages, bouton désactivé |
| `white` | `#FFFFFF` | Cartes, tableaux, champs, menus, encarts |
| `border` | `#E3E9F2` | Contours et séparateurs |
| `text.muted` | `#5B6B82` | Libellés, légendes, icônes inactives |
| `positive` | `#117A4E` | Hausse, succès, état favorable, entrée de cheptel |
| `accent` | `#F5B83D` | Mise en avant, attente, coût. Texte noir dessus, jamais blanc |
| `cost.ink` | `#B45309` | Le jaune quand il s'écrit sur fond clair |
| `red.accent` | `#C8323A` | Baisse, alertes, erreurs, actions destructrices |
| `secondary` | `#6D28D9` | Catégorie secondaire |

**Des aplats pleins, jamais de fond pâle ni de transparence.** Une teinte délavée (pastille vert d'eau, badge rose, sélection bleu ciel) se lit comme un gabarit généré. Un badge, une pastille d'icône, un état sélectionné, une ligne mise en avant prennent la couleur pleine, avec un texte blanc, ou noir sur le jaune. Une surface plus grande (carte d'alerte, notification, encart) reste blanche, bordée de la couleur pleine. Une seule nuance par sens : pas de second rouge, de second vert ni de second jaune pour « faire vif ». Aucune couleur arbitraire supplémentaire : la source est `apps/app/lib/app/theme/wousson_colors.dart`. Le rouge n'est jamais la couleur dominante et n'entre jamais dans la marque.

**Une seule exception, demandée : le bloc Marge de l’accueil.** Il pose le montant sur `positiveTint` (`#E8F5EE`) quand la marge est positive, sur `redTint` (`#FCEBEC`) quand elle est négative, et sur `background` quand elle est nulle. Ces deux teintes ne servent nulle part ailleurs.

Tout texte se lit à 4,5:1 au moins, sur chacun des fonds où il se pose. Le vert `#1FA971` et le rouge `#E5484D` de la maquette n'atteignaient que 3:1 et 3,9:1 : ils ont été foncés jusqu'au seuil. `test/app/theme/contrast_test.dart` échoue si une paire texte et fond redescend en dessous.

### Teintes de l'accueil

Elles colorent l'accueil sans colorer une carte entière : pastilles d'icône, points, courbes, badges de variation, chiffres. Jamais de dégradé. Chaque teinte a un **aplat** (pastille, point, courbe, badge), la couleur du texte posé sur cet aplat, et l'**encre** du chiffre écrit sur le blanc.

| Sens | Aplat | Texte sur l'aplat | Encre sur blanc |
| --- | --- | --- | --- |
| Information (`info`) | `bluePrimary` | blanc | `bluePrimary` |
| Progression (`growth`) | `positive` | blanc | `positive` |
| Coût, attention (`cost`) | `accent` | `neutralInk` | `costInk` |
| Problème (`problem`) | `redAccent` | blanc | `redAccent` |
| Catégorie secondaire (`secondary`) | `secondary` | blanc | `secondary` |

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
