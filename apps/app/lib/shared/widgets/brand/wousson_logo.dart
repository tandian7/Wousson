import 'package:flutter/material.dart';

import '../../../app/theme/wousson_colors.dart';
import '../../../app/theme/wousson_typography.dart';

/// Declinaison de la marque.
enum WoussonLogoVariant {
  /// La forme seule, sans le mot.
  mark,

  /// Forme a gauche, mot a droite.
  horizontal,

  /// Forme au-dessus, mot en dessous.
  vertical,
}

/// Ton de la marque, choisi selon le fond.
enum WoussonLogoTone {
  /// Bleu Wousson. Sur fond clair.
  color,

  /// Blanc. Sur fond bleu ou sur photo sombre.
  white,

  /// Noir d'impression. Documents monochromes.
  black,
}

/// La marque Wousson.
///
/// Point d'entree unique : aucun autre fichier de l'application ne
/// reference un fichier de marque. Les chemins d'assets sont prives a ce
/// fichier, ce qui garantit qu'une regle de l'identite ne peut pas etre
/// contournee en posant une `Image.asset` ailleurs.
///
/// Regles appliquees, issues de `wousson-logo/README.md` :
///
/// * ratio 4 largeurs pour 5 hauteurs, jamais deforme
/// * zone de respect d'une demi-hauteur de forme sur les quatre cotes
/// * taille minimale de 16 px de haut
/// * mot en graisse 800, interlettrage -3 %
/// * aucun contour, aucune ombre, aucun degrade ajoute
/// * jamais de marque en rouge : le ton rouge n'existe pas dans cette API
///
/// Ou l'utiliser : ecran de connexion, splash, en-tete desktop et tablette,
/// en-tete des documents exportes. Sur mobile, la barre haute affiche le
/// titre de l'ecran, pas la marque. Jamais dans un etat vide, un loader ou
/// une boite de dialogue.
class WoussonLogo extends StatelessWidget {
  const WoussonLogo({
    super.key,
    this.variant = WoussonLogoVariant.horizontal,
    this.tone = WoussonLogoTone.color,
    this.height = 48,
    this.applyClearSpace = true,
    this.semanticLabel = 'Wousson',
  });

  /// La forme seule.
  const WoussonLogo.mark({
    Key? key,
    WoussonLogoTone tone = WoussonLogoTone.color,
    double height = 48,
    bool applyClearSpace = true,
  }) : this(
         key: key,
         variant: WoussonLogoVariant.mark,
         tone: tone,
         height: height,
         applyClearSpace: applyClearSpace,
       );

  /// Forme et mot cote a cote.
  const WoussonLogo.horizontal({
    Key? key,
    WoussonLogoTone tone = WoussonLogoTone.color,
    double height = 48,
    bool applyClearSpace = true,
  }) : this(
         key: key,
         variant: WoussonLogoVariant.horizontal,
         tone: tone,
         height: height,
         applyClearSpace: applyClearSpace,
       );

  /// Forme au-dessus du mot.
  const WoussonLogo.vertical({
    Key? key,
    WoussonLogoTone tone = WoussonLogoTone.color,
    double height = 48,
    bool applyClearSpace = true,
  }) : this(
         key: key,
         variant: WoussonLogoVariant.vertical,
         tone: tone,
         height: height,
         applyClearSpace: applyClearSpace,
       );

  final WoussonLogoVariant variant;
  final WoussonLogoTone tone;

  /// Hauteur de la **forme**, pas de l'ensemble.
  ///
  /// C'est l'unite de construction de `wousson-logo/README.md` : ecart,
  /// corps du texte et zone de respect en decoulent tous. Pour les
  /// declinaisons `horizontal` et `vertical`, l'encombrement total est donc
  /// superieur a cette valeur.
  final double height;

  /// Applique la zone de respect du README : une demi-hauteur de forme sur
  /// les quatre cotes.
  ///
  /// A desactiver uniquement lorsque le conteneur garantit deja cet espace,
  /// par exemple une barre laterale au rembourrage suffisant.
  final bool applyClearSpace;

  final String semanticLabel;

  /// Taille minimale a l'ecran, fixee par `wousson-logo/README.md`.
  static const double minimumHeight = 16;

  /// Rapport largeur sur hauteur de la forme : 4 pour 5.
  static const double _shapeAspect = 0.8;

  /// Zone de respect : une demi-hauteur de forme.
  static const double _clearSpaceRatio = 0.5;

  // Ecart entre la forme et le mot.
  //
  // `wousson-logo/README.md` : « Ecart marque et mot : moitie de la largeur
  // de la forme ». La largeur vaut 0,8 fois la hauteur, l'ecart vaut donc
  // 0,4 fois la hauteur.
  //
  // Les fichiers `lockup/*.svg` livres emploient un ecart plus reduit,
  // environ 0,23 fois la hauteur. Le README fait autorite : c'est lui qui
  // est applique ici, ainsi que dans l'image OpenGraph du site. Les SVG
  // devraient etre regeneres pour s'y conformer, ce qui releve du fichier
  // source, pas du code.
  static const double _horizontalGapRatio = 0.4;

  // Corps du texte, releve sur `lockup/wousson-horizontal.svg` : forme de
  // 70 de haut, corps de 40. Le README ne fixe pas cette proportion.
  static const double _horizontalFontRatio = 40 / 70;

  // `lockup/wousson-vertical.svg` : forme de 65 de haut, corps de 30,
  // sommet des capitales a 0,332 fois la hauteur sous la forme.
  static const double _verticalGapRatio = 0.332;
  static const double _verticalFontRatio = 30 / 65;

  double get _effectiveHeight {
    // Une marque sous 16 px n'est plus lisible et sort de la charte. En
    // developpement l'assertion arrete net ; en production on ramene a la
    // taille minimale plutot que de faire tomber l'application d'un
    // exploitant pour une question de logo.
    assert(
      height >= minimumHeight,
      'WoussonLogo : hauteur de $height px demandee, minimum $minimumHeight px '
      '(wousson-logo/README.md). Utiliser une autre représentation si la '
      'place manque.',
    );
    return height < minimumHeight ? minimumHeight : height;
  }

  String get _assetPath => switch (tone) {
    WoussonLogoTone.color => 'assets/brand/wousson_mark.png',
    WoussonLogoTone.white => 'assets/brand/wousson_mark_white.png',
    WoussonLogoTone.black => 'assets/brand/wousson_mark_black.png',
  };

  Color get _wordColor => switch (tone) {
    WoussonLogoTone.color => WoussonColors.bluePrimary,
    WoussonLogoTone.white => WoussonColors.white,
    WoussonLogoTone.black => WoussonColors.neutralInk,
  };

  @override
  Widget build(BuildContext context) {
    final h = _effectiveHeight;

    final content = switch (variant) {
      WoussonLogoVariant.mark => _buildMark(h),
      WoussonLogoVariant.horizontal => _buildHorizontal(h),
      WoussonLogoVariant.vertical => _buildVertical(h),
    };

    final spaced = applyClearSpace
        ? Padding(padding: EdgeInsets.all(h * _clearSpaceRatio), child: content)
        : content;

    return Semantics(
      label: semanticLabel,
      image: true,
      excludeSemantics: true,
      child: spaced,
    );
  }

  Widget _buildMark(double h) {
    return Image.asset(
      _assetPath,
      height: h,
      width: h * _shapeAspect,
      // `fill` avec une boite au ratio exact : la forme ne peut pas etre
      // deformee, meme si le parent impose d'autres contraintes.
      fit: BoxFit.fill,
      filterQuality: FilterQuality.medium,
    );
  }

  Widget _buildHorizontal(double h) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: <Widget>[
        _buildMark(h),
        SizedBox(width: h * _horizontalGapRatio),
        _buildWord(h * _horizontalFontRatio),
      ],
    );
  }

  Widget _buildVertical(double h) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: <Widget>[
        _buildMark(h),
        SizedBox(height: h * _verticalGapRatio),
        _buildWord(h * _verticalFontRatio),
      ],
    );
  }

  Widget _buildWord(double fontSize) {
    return Text(
      'Wousson',
      // Le mot fait partie de la marque : ni la taille de police du systeme
      // ni le theme ambiant ne doivent le deformer.
      textScaler: TextScaler.noScaling,
      style: TextStyle(
        fontFamily: WoussonTypography.wordmarkFamily,
        fontWeight: FontWeight.w800,
        fontSize: fontSize,
        letterSpacing: fontSize * WoussonTypography.wordmarkLetterSpacing,
        color: _wordColor,
        height: 1,
        decoration: TextDecoration.none,
      ),
    );
  }
}
