# Logo Wousson

Piste retenue : l'oeuf compteur, sans signature.

## Contenu

    mark/        marque seule (couleur, blanc, noir)
    lockup/      marque + mot (horizontal, vertical, blanc, noir)
    app-icon/    icones d'application, 48 a 1024 px
    favicon/     favicon 16 et 32 px, forme pleine simplifiee

Tous les fichiers sont en SVG, donc redimensionnables sans perte.
Pour obtenir des PNG : ouvrir le SVG dans un navigateur ou passer par
un outil de conversion, en conservant le carre exact pour les icones.

## Couleurs

    Bleu principal   #124483
    Bleu tres clair  #E9F1FC
    Blanc            #FFFFFF
    Noir impression  #1F2937

Le rouge ECF #DA1F26 n'entre jamais dans le logo. Il reste reserve aux
alertes et aux actions dans l'interface.

## Construction

    Ratio de la forme        4 largeurs pour 5 hauteurs
    Remplissage              58 % de la hauteur interieure, depuis le bas
    Epaisseur du contour     6 % de la largeur de la forme
    Ecart marque et mot      moitie de la largeur de la forme
    Zone de respect          une demi hauteur de forme sur les 4 cotes
    Taille minimale          16 px de haut a l'ecran, 6 mm a l'impression

## Typographie

Affogato en graisse 800, interlettrage -3 %. A defaut, Plus Jakarta Sans
en graisse 800. Le mot ne s'ecrit jamais en graisse legere ni avec un
interlettrage positif.

Les SVG referencent la police par son nom : pour un rendu garanti chez un
imprimeur, vectoriser le texte avant envoi.

## A ne pas faire

* marque en rouge
* deformation du ratio 4x5
* remplissage partant du haut
* mot en graisse legere ou interlettre
* ajout d'un contour, d'une ombre ou d'un degrade

## Icones d'application

Le fond bleu est plein, le rayon des coins vaut 23,4 % de la taille.
Sous 20 px, contour et remplissage fusionnent : l'oeuf devient une forme
pleine blanche. C'est la seule simplification autorisee, elle est deja
appliquee dans le dossier favicon.
