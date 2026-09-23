import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../app/theme/wousson_colors.dart';
import '../../../app/theme/wousson_theme.dart';
import '../../../core/i18n/l10n.dart';
import '../../../shared/widgets/brand/wousson_logo.dart';

/// Le panneau illustre de la connexion, sur tablette et ordinateur.
///
/// UN DESSIN, PAS UN ECRAN. Trois telephones montrent l'application a
/// echelle fixe, puis `FittedBox` ajuste l'ensemble au panneau : les
/// dimensions ci-dessous sont celles du dessin, pas des tokens d'interface.
/// Les couleurs, elles, restent celles de la palette.
///
/// Le contenu suit le domaine : une ferme, des pondeuses et des poussins,
/// une collecte en alveoles. Ni lot ni bande (ADR-009).
class SignInShowcase extends StatelessWidget {
  const SignInShowcase({super.key});

  static const Size _stage = Size(660, 500);

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: context.l10n.signInShowcaseLabel,
      image: true,
      child: ExcludeSemantics(
        child: ClipRRect(
          borderRadius: const BorderRadius.all(
            Radius.circular(WoussonRadius.panel),
          ),
          child: CustomPaint(
            painter: const _ScenePainter(),
            child: Padding(
              padding: const EdgeInsets.all(WoussonSpacing.xl),
              child: Center(
                child: FittedBox(
                  child: SizedBox.fromSize(
                    size: _stage,
                    child: const Stack(
                      clipBehavior: Clip.none,
                      children: <Widget>[
                        Positioned(
                          left: 50,
                          top: 75,
                          child: _Tilted(angle: -7, child: _WelcomePhone()),
                        ),
                        Positioned(
                          left: 420,
                          top: 75,
                          child: _Tilted(angle: 7, child: _CollectionPhone()),
                        ),
                        Positioned(left: 225, top: 35, child: _TodayPhone()),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Ciel, soleil, nuages, collines. En bleus de marque : la palette n'a
/// ni vert ni jaune.
class _ScenePainter extends CustomPainter {
  const _ScenePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[
            WoussonColors.blueLight2,
            WoussonColors.blueLightest,
            WoussonColors.white,
          ],
          stops: <double>[0, 0.55, 1],
        ).createShader(rect),
    );

    final sun = Offset(size.width * 0.8, 108);
    canvas
      ..drawCircle(
        sun,
        82,
        Paint()..color = WoussonColors.white.withValues(alpha: 0.4),
      )
      ..drawCircle(sun, 60, Paint()..color = WoussonColors.white);

    final cloud = Paint()..color = WoussonColors.white.withValues(alpha: 0.9);
    canvas
      ..drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(size.width * 0.1, 70, 130, 34),
          const Radius.circular(17),
        ),
        cloud,
      )
      ..drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(size.width * 0.24, 120, 80, 24),
          const Radius.circular(12),
        ),
        cloud,
      );

    canvas
      ..drawOval(
        Rect.fromLTWH(
          -size.width * 0.5,
          size.height * 0.76,
          size.width * 1.6,
          size.height * 0.62,
        ),
        Paint()..color = WoussonColors.blueLight2,
      )
      ..drawOval(
        Rect.fromLTWH(
          size.width * 0.1,
          size.height * 0.81,
          size.width * 1.5,
          size.height * 0.55,
        ),
        Paint()..color = WoussonColors.blueLight,
      );
  }

  @override
  bool shouldRepaint(covariant _ScenePainter oldDelegate) => false;
}

class _Tilted extends StatelessWidget {
  const _Tilted({required this.angle, required this.child});

  /// En degres.
  final double angle;
  final Widget child;

  @override
  Widget build(BuildContext context) =>
      Transform.rotate(angle: angle * math.pi / 180, child: child);
}

/// Un telephone : cadre sombre, barre d'etat, ecran.
class _Phone extends StatelessWidget {
  const _Phone({
    required this.width,
    required this.height,
    required this.child,
    this.padding = const EdgeInsets.symmetric(horizontal: 12),
    this.screen = WoussonColors.white,
  });

  final double width;
  final double height;
  final EdgeInsets padding;
  final Color screen;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: screen,
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: WoussonColors.neutralInk, width: 6),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: WoussonColors.neutralInk.withValues(alpha: 0.35),
            blurRadius: 40,
            offset: const Offset(0, 24),
            spreadRadius: -16,
          ),
        ],
      ),
      child: Padding(
        padding: padding,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            SizedBox(
              height: 20,
              child: Row(
                children: <Widget>[
                  Text('9:41', style: _text(context, 8, bold: true)),
                  const Spacer(),
                  for (final icon in <IconData>[
                    Icons.signal_cellular_alt,
                    Icons.wifi,
                    Icons.battery_full,
                  ])
                    Icon(icon, size: 9, color: WoussonColors.neutralInk),
                ],
              ),
            ),
            Expanded(child: child),
          ],
        ),
      ),
    );
  }
}

TextStyle _text(
  BuildContext context,
  double size, {
  bool bold = false,
  Color color = WoussonColors.neutralInk,
}) => (Theme.of(context).textTheme.bodySmall ?? const TextStyle()).copyWith(
  fontSize: size,
  height: 1.2,
  fontWeight: bold ? FontWeight.w800 : FontWeight.w500,
  color: color,
);

String _locale(BuildContext context) =>
    Localizations.localeOf(context).toLanguageTag();

/// A gauche : l'accueil, la marque et ce qu'on vient y faire.
class _WelcomePhone extends StatelessWidget {
  const _WelcomePhone();

  @override
  Widget build(BuildContext context) {
    return _Phone(
      width: 190,
      height: 390,
      // Le bord droit passe sous le telephone central.
      padding: const EdgeInsets.fromLTRB(12, 0, 44, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          const SizedBox(height: 6),
          Expanded(
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: WoussonColors.blueLightest,
                borderRadius: BorderRadius.circular(18),
              ),
              child: const Center(
                child: WoussonLogo.mark(height: 72, applyClearSpace: false),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            context.l10n.signInShowcaseTagline,
            style: _text(context, 15, bold: true),
          ),
          const SizedBox(height: 12),
          Row(
            children: <Widget>[
              for (final active in <bool>[true, false, false])
                Container(
                  margin: const EdgeInsets.only(right: 4),
                  width: active ? 14 : 5,
                  height: 5,
                  decoration: BoxDecoration(
                    color: active
                        ? WoussonColors.bluePrimary
                        : WoussonColors.blueLight2,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              const Spacer(),
              Container(
                width: 34,
                height: 34,
                decoration: const BoxDecoration(
                  color: WoussonColors.bluePrimary,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.arrow_forward,
                  size: 16,
                  color: WoussonColors.white,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
        ],
      ),
    );
  }
}

/// Au centre : la journee de la ferme.
class _TodayPhone extends StatelessWidget {
  const _TodayPhone();

  static const List<double> _week = <double>[
    0.55,
    0.68,
    0.6,
    0.78,
    0.72,
    0.85,
    0.95,
  ];

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final locale = _locale(context);

    return _Phone(
      width: 210,
      height: 430,
      screen: WoussonColors.white,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          const SizedBox(height: 6),
          const Align(
            alignment: Alignment.centerLeft,
            child: WoussonLogo.horizontal(height: 18, applyClearSpace: false),
          ),
          const SizedBox(height: 12),
          Row(
            children: <Widget>[
              for (final (icon, label) in <(IconData, String)>[
                (Icons.egg_outlined, l.catLayers),
                (Icons.pets_outlined, l.catChicks),
                (Icons.inventory_2_outlined, l.navFeed),
                (Icons.edit_note_outlined, l.navCollection),
              ])
                Expanded(
                  child: Column(
                    children: <Widget>[
                      Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: WoussonColors.blueLightest,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(
                          icon,
                          size: 16,
                          color: WoussonColors.bluePrimary,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: _text(context, 7),
                      ),
                    ],
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Text(l.periodToday, style: _text(context, 9, bold: true)),
          const SizedBox(height: 6),
          Row(
            children: <Widget>[
              Expanded(
                child: _Stat(
                  label: l.prodEggsProduced,
                  value: NumberFormat.decimalPattern(locale).format(1240),
                  filled: true,
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: _Stat(
                  label: l.prodLayingRate,
                  value: NumberFormat.percentPattern(locale).format(0.87),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Expanded(
            child: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                border: Border.all(color: WoussonColors.blueLight2),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Text(l.signInShowcaseWeek, style: _text(context, 9)),
                  const SizedBox(height: 6),
                  Expanded(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: <Widget>[
                        for (var i = 0; i < _week.length; i++)
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 2.5,
                              ),
                              child: FractionallySizedBox(
                                heightFactor: _week[i],
                                child: DecoratedBox(
                                  decoration: BoxDecoration(
                                    color: i == _week.length - 1
                                        ? WoussonColors.bluePrimary
                                        : WoussonColors.blueLight2,
                                    borderRadius: BorderRadius.circular(3),
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value, this.filled = false});

  final String label;
  final String value;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final ink = filled ? WoussonColors.white : WoussonColors.neutralInk;
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: filled ? WoussonColors.bluePrimary : WoussonColors.white,
        border: Border.all(
          color: filled ? WoussonColors.bluePrimary : WoussonColors.blueLight2,
        ),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: _text(context, 8, color: ink),
          ),
          Text(value, style: _text(context, 15, bold: true, color: ink)),
        ],
      ),
    );
  }
}

/// A droite : la collecte du jour, en alveoles et a l'unite.
class _CollectionPhone extends StatelessWidget {
  const _CollectionPhone();

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final locale = _locale(context);

    return _Phone(
      width: 190,
      height: 390,
      // Le bord gauche passe sous le telephone central.
      padding: const EdgeInsets.fromLTRB(46, 0, 14, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          const SizedBox(height: 6),
          Text(
            l.navCollection,
            style: _text(
              context,
              12,
              bold: true,
              color: WoussonColors.bluePrimary,
            ),
          ),
          const SizedBox(height: 10),
          _Field(
            label: l.periodToday,
            value: DateFormat.yMd(locale).format(DateTime(2026, 9, 23)),
          ),
          const SizedBox(height: 8),
          Row(
            children: <Widget>[
              Expanded(
                child: _Field(label: l.prodTrays, value: '41', focused: true),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: _Field(label: l.prodLooseEggs, value: '10'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          _Field(label: l.prodBrokenEggs, value: '6'),
          const Spacer(),
          Container(
            height: 30,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: WoussonColors.bluePrimary,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              l.commonSave,
              style: _text(context, 9, bold: true, color: WoussonColors.white),
            ),
          ),
          const SizedBox(height: 14),
        ],
      ),
    );
  }
}

class _Field extends StatelessWidget {
  const _Field({
    required this.label,
    required this.value,
    this.focused = false,
  });

  final String label;
  final String value;
  final bool focused;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: _text(context, 8),
        ),
        const SizedBox(height: 3),
        Container(
          height: 22,
          alignment: Alignment.centerLeft,
          padding: const EdgeInsets.symmetric(horizontal: 6),
          decoration: BoxDecoration(
            border: Border.all(
              color: focused
                  ? WoussonColors.bluePrimary
                  : WoussonColors.blueLight2,
              width: focused ? 1.5 : 1,
            ),
            borderRadius: BorderRadius.circular(6),
          ),
          child: Text(value, style: _text(context, 9, bold: focused)),
        ),
      ],
    );
  }
}
