# Generation des rasters de marque

Produit tous les PNG et l'image OpenGraph a partir des SVG de
`wousson-logo/`. A relancer apres toute modification de l'identite
visuelle.

```bash
python tools/brand/generate.py
```

## Prerequis

| Outil | Role |
| --- | --- |
| `resvg` | rasterisation SVG fidele, avec controle du canal alpha |
| `Pillow` | suppression de l'alpha pour iOS, generation du `.ico` |

```bash
pip install pillow
```

`resvg` se telecharge depuis ses releases GitHub, version `0.47.0` ou
plus recente pour Windows.

## Ce que le script garantit

* **Aucun redessin.** La geometrie est reproduite depuis les regles de
  construction du README de la marque, verifiees au centieme contre les
  fichiers livres.
* **iOS sans arrondi ni alpha.** Apple applique son propre masque : un
  rayon dans la source produirait un double arrondi, et un canal alpha
  fait rejeter la soumission.
* **Avant-plan Android dans la zone sure.** Marque de 54 dp sur un
  canevas de 108, diagonale de 69,1 dp pour 72 disponibles.
* **Centrage mesure, pas estime.** L'image OpenGraph est rendue, son
  encre mesuree, puis recentree. Aucune constante devinee.

## Ecart connu avec les fichiers livres

Le README de la marque fixe l'ecart entre la forme et le mot a la moitie
de la largeur de la forme, soit 0,4 fois sa hauteur. Les fichiers
`lockup/*.svg` livres emploient environ 0,23.

Le README fait autorite : c'est sa regle qui est appliquee ici et dans le
widget Flutter. Les SVG gagneraient a etre regeneres pour s'y conformer.
