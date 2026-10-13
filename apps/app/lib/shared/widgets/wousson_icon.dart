import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// Les icones metier de Wousson, une par fonction.
///
/// L'IDENTIFIANT EST STABLE : il nomme le fichier `assets/icons/<id>.svg`.
/// La meme fonction porte la meme icone partout, menu, carte ou alerte ;
/// seules la taille et la couleur changent.
///
/// Les originaux sont dans `icones_wousson/`, a la racine du depot.
/// `taux-de-ponte` et `marge` ont ete dessines a part, dans le meme style :
/// la maquette n'en fournissait pas.
enum WoussonGlyph {
  accueil('accueil'),
  effectif('effectif'),
  arrivages('arrivages'),
  mouvements('mouvements'),
  ponte('ponte'),
  stocks('stocks'),
  depenses('depenses'),
  ventes('ventes'),
  creances('creances'),
  marges('marges'),
  bilanMensuel('bilan-mensuel'),
  fermes('fermes'),
  utilisateurs('utilisateurs'),
  monProfil('mon-profil'),
  oeufsProduits('oeufs-produits'),
  tauxDePonte('taux-de-ponte'),
  marge('marge'),
  coutAlveole('cout-alveole');

  const WoussonGlyph(this.id);

  final String id;

  String get asset => 'assets/icons/$id.svg';
}

/// Une icone metier, a la taille et dans la couleur du contexte.
///
/// Sans [size] ni [color], elle suit l'`IconTheme` comme un `Icon` : une
/// barre de navigation lui donne ses couleurs actif et inactif sans qu'on
/// les repete.
///
/// LES DETAILS SONT EVIDES, PAS PEINTS. Les SVG dessinent leurs traits
/// interieurs en blanc. Peints tels quels, ils disparaitraient sur une
/// icone blanche, celle de la barre laterale, et l'icone deviendrait une
/// tache. Ils sont donc retires de la forme : on voit le fond a travers,
/// quel qu'il soit.
class WoussonIcon extends StatefulWidget {
  const WoussonIcon(
    this.glyph, {
    this.size,
    this.color,
    this.semanticLabel,
    super.key,
  });

  final WoussonGlyph glyph;
  final double? size;
  final Color? color;

  /// Nul pour une icone decorative, posee a cote de son libelle.
  final String? semanticLabel;

  @override
  State<WoussonIcon> createState() => _WoussonIconState();
}

class _WoussonIconState extends State<WoussonIcon> {
  _Glyph? _loaded;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _load();
  }

  @override
  void didUpdateWidget(WoussonIcon old) {
    super.didUpdateWidget(old);
    if (old.glyph != widget.glyph) _load();
  }

  void _load() {
    final glyph = widget.glyph;
    _loaded = _Glyph.cache[glyph];
    if (_loaded != null) return;

    _Glyph.load(glyph, DefaultAssetBundle.of(context)).then((loaded) {
      if (!mounted || widget.glyph != glyph) return;
      setState(() => _loaded = loaded);
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = IconTheme.of(context);
    final size = widget.size ?? theme.size ?? 24;
    final color = widget.color ?? theme.color ?? const Color(0xFF000000);
    final loaded = _loaded;

    final icon = SizedBox.square(
      dimension: size,
      child: loaded == null
          ? null
          : CustomPaint(painter: _GlyphPainter(loaded, color)),
    );

    return widget.semanticLabel == null
        ? ExcludeSemantics(child: icon)
        : Semantics(label: widget.semanticLabel, image: true, child: icon);
  }
}

/// Une icone lue et decoupee : la forme, et ses details a evider.
class _Glyph {
  _Glyph(this.shape, this.details);

  final PictureInfo shape;
  final PictureInfo? details;

  static final Map<WoussonGlyph, _Glyph> cache = <WoussonGlyph, _Glyph>{};
  static final Map<WoussonGlyph, Future<_Glyph>> _pending =
      <WoussonGlyph, Future<_Glyph>>{};

  static Future<_Glyph> load(WoussonGlyph glyph, AssetBundle bundle) =>
      _pending[glyph] ??= () async {
        final source = await bundle.loadString(glyph.asset);
        final (shape, details) = splitGlyph(source);

        final loaded = _Glyph(
          await vg.loadPicture(SvgStringLoader(shape), null),
          details == null
              ? null
              : await vg.loadPicture(SvgStringLoader(details), null),
        );
        cache[glyph] = loaded;
        return loaded;
      }();
}

/// Separe la forme d'une icone de ses details blancs.
///
/// Les deux SVG gardent l'en-tete de l'original, donc sa `viewBox` : ils se
/// superposent exactement. Les details passent en noir, une couleur opaque
/// quelconque, puisqu'ils ne servent qu'a evider.
@visibleForTesting
(String shape, String? details) splitGlyph(String svg) {
  final header = RegExp(r'<svg[^>]*>').firstMatch(svg)!.group(0)!;
  final elements = RegExp(
    r'<(path|circle|ellipse|rect|polygon|line)\b[^>]*/>',
  ).allMatches(svg).map((m) => m.group(0)!).toList(growable: false);

  bool isDetail(String element) => RegExp(
    '(fill|stroke)="#fff(fff)?"',
    caseSensitive: false,
  ).hasMatch(element);

  final shape = elements.where((e) => !isDetail(e)).join();
  final details = elements
      .where(isDetail)
      .map(
        (e) => e.replaceAll(RegExp('#fff(fff)?', caseSensitive: false), '#000'),
      )
      .join();

  return (
    '$header$shape</svg>',
    details.isEmpty ? null : '$header$details</svg>',
  );
}

class _GlyphPainter extends CustomPainter {
  _GlyphPainter(this.glyph, this.color);

  final _Glyph glyph;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final source = glyph.shape.size;
    if (source.isEmpty) return;

    // Contenue et centree : les silhouettes tracees ne sont pas carrees.
    final scale = math.min(
      size.width / source.width,
      size.height / source.height,
    );
    final dx = (size.width - source.width * scale) / 2;
    final dy = (size.height - source.height * scale) / 2;

    canvas.saveLayer(
      Offset.zero & size,
      Paint()..colorFilter = ui.ColorFilter.mode(color, BlendMode.srcIn),
    );
    canvas
      ..translate(dx, dy)
      ..scale(scale)
      ..drawPicture(glyph.shape.picture);

    final details = glyph.details;
    if (details != null) {
      canvas
        ..saveLayer(null, Paint()..blendMode = BlendMode.dstOut)
        ..drawPicture(details.picture)
        ..restore();
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_GlyphPainter old) =>
      old.glyph != glyph || old.color != color;
}
