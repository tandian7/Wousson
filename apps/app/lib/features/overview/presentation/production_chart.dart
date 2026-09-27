import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../app/theme/wousson_colors.dart';
import '../../../app/theme/wousson_theme.dart';
import '../../../core/i18n/l10n.dart';
import '../../../shared/utils/french_number.dart';
import '../../insights/domain/period.dart';
import '../../insights/domain/period_metrics.dart';
import '../../insights/presentation/metric_widgets.dart';

/// Les œufs en barres, le taux de ponte en ligne, jour par jour.
///
/// Dessine sans bibliotheque (voir « Dependances » dans `CLAUDE.md`). Un
/// jour sans collecte garde sa place : sa barre vaut zero et la ligne s'y
/// interrompt, pour que le trou se voie au lieu d'etre relie par-dessus.
class ProductionChart extends StatelessWidget {
  const ProductionChart({required this.rows, required this.grain, super.key});

  final List<ProductionMetrics> rows;

  /// Maille des barres : des jours, ou des mois sur une annee.
  final PeriodGrain grain;

  static const double height = 240;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final axis = (text.labelSmall ?? const TextStyle()).copyWith(
      color: WoussonColors.textMuted,
      fontWeight: FontWeight.w400,
    );

    return Semantics(
      label: context.l10n.homeChartLabel,
      child: SizedBox(
        height: height,
        width: double.infinity,
        child: CustomPaint(
          painter: _ChartPainter(
            eggs: <int>[for (final row in rows) row.totalEggs],
            rates: <double?>[for (final row in rows) row.layingRatePercent],
            labels: <String>[
              for (final row in rows) shortPeriodLabel(row.period, grain),
            ],
            axis: axis,
          ),
        ),
      ),
    );
  }
}

/// La legende, au-dessus du graphique.
class ProductionChartLegend extends StatelessWidget {
  const ProductionChartLegend({super.key});

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return Wrap(
      spacing: WoussonSpacing.md,
      runSpacing: WoussonSpacing.xs,
      children: <Widget>[
        _LegendItem(color: WoussonColors.blueMedium, label: l.prodEggsProduced),
        _LegendItem(color: WoussonColors.bluePrimary, label: l.prodLayingRate),
      ],
    );
  }
}

class _LegendItem extends StatelessWidget {
  const _LegendItem({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: WoussonSpacing.xs + 2),
        Text(
          label,
          style: Theme.of(
            context,
          ).textTheme.bodySmall?.copyWith(color: WoussonColors.textMuted),
        ),
      ],
    );
  }
}

class _ChartPainter extends CustomPainter {
  _ChartPainter({
    required this.eggs,
    required this.rates,
    required this.labels,
    required this.axis,
  });

  final List<int> eggs;
  final List<double?> rates;
  final List<String> labels;
  final TextStyle axis;

  static const double _left = 48;
  static const double _right = 40;
  static const double _top = 8;
  static const double _bottom = 24;
  static const int _gridLines = 4;

  @override
  void paint(Canvas canvas, Size size) {
    if (eggs.isEmpty) return;

    final plot = Rect.fromLTRB(
      _left,
      _top,
      size.width - _right,
      size.height - _bottom,
    );
    final eggsMax = _niceCeiling(eggs.reduce(math.max).toDouble());

    // Grille tres legere, et les deux echelles : œufs a gauche, pour cent
    // a droite.
    final grid = Paint()
      ..color = WoussonColors.border
      ..strokeWidth = 1;
    for (var i = 0; i <= _gridLines; i++) {
      final y = plot.bottom - plot.height * i / _gridLines;
      canvas.drawLine(Offset(plot.left, y), Offset(plot.right, y), grid);
      _text(
        canvas,
        formatInteger(eggsMax * i / _gridLines),
        Offset(plot.left - WoussonSpacing.sm, y),
        align: _Align.right,
      );
      _text(
        canvas,
        '${100 * i ~/ _gridLines} %',
        Offset(plot.right + WoussonSpacing.sm, y),
        align: _Align.left,
      );
    }

    final slot = plot.width / eggs.length;
    final barWidth = math.min(slot * 0.56, 28.0);
    final bar = Paint()..color = WoussonColors.blueMedium;
    final step = eggs.length > 12 ? (eggs.length / 6).ceil() : 1;

    for (var i = 0; i < eggs.length; i++) {
      final center = plot.left + slot * (i + 0.5);
      final top = plot.bottom - plot.height * eggs[i] / eggsMax;
      if (eggs[i] > 0) {
        canvas.drawRRect(
          RRect.fromRectAndCorners(
            Rect.fromLTRB(
              center - barWidth / 2,
              top,
              center + barWidth / 2,
              plot.bottom,
            ),
            topLeft: const Radius.circular(4),
            topRight: const Radius.circular(4),
          ),
          bar,
        );
      }
      // Le dernier jour est toujours nomme : c'est celui qu'on cherche.
      if (i % step == 0 || i == eggs.length - 1) {
        _text(
          canvas,
          labels[i],
          Offset(center, plot.bottom + WoussonSpacing.xs),
          align: _Align.top,
        );
      }
    }

    final line = Paint()
      ..color = WoussonColors.bluePrimary
      ..strokeWidth = 2.5
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round;
    final dotFill = Paint()..color = WoussonColors.infoMark;
    final dotStroke = Paint()
      ..color = WoussonColors.white
      ..strokeWidth = 1.5
      ..style = PaintingStyle.stroke;

    final points = <Offset?>[
      for (var i = 0; i < rates.length; i++)
        rates[i] == null
            ? null
            : Offset(
                plot.left + slot * (i + 0.5),
                plot.bottom - plot.height * rates[i]!.clamp(0, 100) / 100,
              ),
    ];

    // Une nappe tres legere sous chaque troncon de la courbe. Elle
    // s'arrete la ou la ligne s'interrompt : un trou reste un trou.
    final wash = Paint()
      ..color = WoussonColors.infoMark.withValues(alpha: 0.08);
    var run = <Offset>[];
    void fill() {
      if (run.length > 1) {
        canvas.drawPath(
          Path()..addPolygon(<Offset>[
            Offset(run.first.dx, plot.bottom),
            ...run,
            Offset(run.last.dx, plot.bottom),
          ], true),
          wash,
        );
      }
      run = <Offset>[];
    }

    for (final point in points) {
      point == null ? fill() : run.add(point);
    }
    fill();

    var path = Path();
    var open = false;
    for (final point in points) {
      if (point == null) {
        canvas.drawPath(path, line);
        path = Path();
        open = false;
        continue;
      }
      open ? path.lineTo(point.dx, point.dy) : path.moveTo(point.dx, point.dy);
      open = true;
    }
    canvas.drawPath(path, line);

    if (eggs.length <= 14) {
      for (final point in points.whereType<Offset>()) {
        canvas
          ..drawCircle(point, 3.5, dotFill)
          ..drawCircle(point, 3.5, dotStroke);
      }
    }
  }

  /// Un plafond rond au-dessus de [peak], pour des graduations lisibles.
  static double _niceCeiling(double peak) {
    if (peak <= 0) return _gridLines.toDouble();
    final raw = peak * 1.1 / _gridLines;
    final magnitude = math.pow(10, (math.log(raw) / math.ln10).floor());
    final unit = <double>[
      1,
      2,
      2.5,
      5,
      10,
    ].map((f) => f * magnitude).firstWhere((u) => u >= raw);
    return unit * _gridLines;
  }

  void _text(Canvas canvas, String value, Offset at, {required _Align align}) {
    final painter = TextPainter(
      text: TextSpan(text: value, style: axis),
      textDirection: TextDirection.ltr,
    )..layout();
    final offset = switch (align) {
      _Align.left => Offset(at.dx, at.dy - painter.height / 2),
      _Align.right => Offset(at.dx - painter.width, at.dy - painter.height / 2),
      _Align.top => Offset(at.dx - painter.width / 2, at.dy),
    };
    painter.paint(canvas, offset);
  }

  @override
  bool shouldRepaint(covariant _ChartPainter old) =>
      !_same(old.eggs, eggs) ||
      !_same(old.rates, rates) ||
      !_same(old.labels, labels) ||
      old.axis != axis;

  static bool _same<T>(List<T> a, List<T> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}

enum _Align { left, right, top }

/// Une courbe minuscule, a droite d'un indicateur.
class Sparkline extends StatelessWidget {
  const Sparkline({
    required this.values,
    this.color = WoussonColors.infoMark,
    super.key,
  });

  final List<double> values;

  /// La teinte de la carte qui la porte.
  final Color color;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: SizedBox(
        width: 64,
        height: 28,
        child: CustomPaint(painter: _SparkPainter(values, color)),
      ),
    );
  }
}

class _SparkPainter extends CustomPainter {
  _SparkPainter(this.values, this.color);

  final List<double> values;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.length < 2) return;
    final low = values.reduce(math.min);
    final high = values.reduce(math.max);
    final span = high - low == 0 ? 1 : high - low;
    final path = Path();
    for (var i = 0; i < values.length; i++) {
      final point = Offset(
        size.width * i / (values.length - 1),
        size.height - size.height * (values[i] - low) / span,
      );
      i == 0
          ? path.moveTo(point.dx, point.dy)
          : path.lineTo(point.dx, point.dy);
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..strokeWidth = 1.5
        ..style = PaintingStyle.stroke
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(covariant _SparkPainter old) =>
      !_ChartPainter._same(old.values, values) || old.color != color;
}
