import 'package:flutter/material.dart';

import '../../../app/theme/wousson_colors.dart';
import '../../../app/theme/wousson_theme.dart';
import '../../../core/i18n/l10n.dart';
import '../../../core/money/currency.dart';
import '../../../shared/utils/french_number.dart';
import '../domain/period.dart';
import '../domain/period_metrics.dart';

/// Un chiffre, son libelle, et rien de plus.
///
/// LE TIRET N'EST PAS UN ZERO. `value` a `null` affiche «, » : une donnee
/// absente et une valeur nulle appellent des reactions opposees, et les
/// confondre est la faute la plus couteuse d'un tableau d'indicateurs.
class MetricTile extends StatelessWidget {
  const MetricTile({
    required this.label,
    required this.value,
    this.unit,
    this.tone,
    super.key,
  });

  final String label;
  final String? value;
  final String? unit;
  final Color? tone;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(
          label,
          style: theme.textTheme.labelSmall?.copyWith(
            color: WoussonColors.textMuted,
          ),
        ),
        const SizedBox(height: WoussonSpacing.xs),
        // LE NOMBRE RETRECIT, IL NE SE COUPE PAS. Une tuile fait la moitie
        // d'un telephone ; « 4 200 000 GNF » y debordait par la droite.
        //
        // `FittedBox` plutot qu'une ellipse : sur un montant, « 4 200 0… »
        // est pire que rien, on croit lire un chiffre et on en lit un
        // autre. Reduit, il reste juste.
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: <Widget>[
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  value ?? context.l10n.metricNotComputed,
                  maxLines: 1,
                  style: theme.textTheme.headlineSmall?.copyWith(
                    color: value == null
                        ? WoussonColors.textMuted
                        : (tone ?? WoussonColors.bluePrimary),
                  ),
                ),
              ),
            ),
            if (unit != null && value != null) ...<Widget>[
              const SizedBox(width: WoussonSpacing.xs),
              Text(
                unit!,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: WoussonColors.textMuted,
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }
}

/// Grille de chiffres, deux par ligne sur telephone.
class MetricGrid extends StatelessWidget {
  const MetricGrid({required this.tiles, super.key});

  final List<Widget> tiles;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        // Deux colonnes sur telephone, quatre au-dela. Trois chiffres par
        // ligne sur un ecran de 360 px tronqueraient les nombres a quatre
        // chiffres, et un total d'oeufs en a souvent cinq.
        final columns = constraints.maxWidth >= 640 ? 4 : 2;
        final width =
            (constraints.maxWidth - WoussonSpacing.lg * (columns - 1)) /
            columns;

        return Wrap(
          spacing: WoussonSpacing.lg,
          runSpacing: WoussonSpacing.lg,
          children: <Widget>[
            for (final tile in tiles) SizedBox(width: width, child: tile),
          ],
        );
      },
    );
  }
}

/// Histogramme minimal d'une serie de periodes.
///
/// SANS BIBLIOTHEQUE DE GRAPHIQUES. Une dependance de plus se demande avant
/// d'etre ajoutee (`CLAUDE.md`), et ce qu'on veut montrer ici, une
/// tendance sur quelques periodes, tient en quelques `Container`.
///
/// LES PERIODES VIDES SONT DESSINEES. Une periode sans donnee est une barre
/// a zero, pas une barre absente : sauter les creux ferait disparaitre une
/// chute de production au lieu de la montrer. C'est aussi ce que garantit
/// `generate_series` cote base (ADR-010).
class PeriodBars extends StatelessWidget {
  const PeriodBars({
    required this.values,
    required this.labels,
    this.height = 120,
    super.key,
  });

  final List<double> values;
  final List<String> labels;
  final double height;

  @override
  Widget build(BuildContext context) {
    if (values.isEmpty) return const SizedBox.shrink();

    final theme = Theme.of(context);
    final peak = values.fold<double>(0, (a, b) => a > b ? a : b);
    final labelStyle = theme.textTheme.labelSmall?.copyWith(
      color: WoussonColors.textMuted,
    );

    // La largeur reelle du libelle le plus long, a la taille de texte
    // choisie par l'utilisateur : une largeur supposee laissait deux
    // dates se chevaucher sur un telephone.
    final scaler = MediaQuery.textScalerOf(context);
    final direction = Directionality.of(context);
    var widest = 0.0;
    for (final label in labels) {
      final painter = TextPainter(
        text: TextSpan(text: label, style: labelStyle),
        textDirection: direction,
        textScaler: scaler,
        maxLines: 1,
      )..layout();
      if (painter.width > widest) widest = painter.width;
      painter.dispose();
    }

    return Column(
      children: <Widget>[
        SizedBox(
          height: height,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: <Widget>[
              for (var i = 0; i < values.length; i++)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 1),
                    child: Container(
                      // Une hauteur minimale de 2 px : une periode a zero
                      // doit rester visible comme un creux, pas disparaitre
                      // et laisser croire qu'elle n'existe pas.
                      height: peak == 0
                          ? 2
                          : (values[i] / peak * height).clamp(2, height),
                      decoration: const BoxDecoration(
                        color: WoussonColors.bluePrimary,
                        borderRadius: BorderRadius.vertical(
                          top: Radius.circular(2),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: WoussonSpacing.xs),
        // Chaque libelle est centre sous sa barre, sans etre borne a sa
        // largeur ; les bords le retiennent dans le cadre.
        LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            final labelWidth = widest.ceilToDouble().clamp(0.0, width);
            return SizedBox(
              height: 16 * scaler.scale(1),
              child: Stack(
                children: <Widget>[
                  for (final slot in placeBarLabels(
                    count: values.length,
                    width: width,
                    labelWidth: labelWidth,
                  ))
                    Positioned(
                      left: slot.left,
                      width: labelWidth,
                      child: Text(
                        labels[slot.index],
                        maxLines: 1,
                        textAlign: TextAlign.center,
                        overflow: TextOverflow.clip,
                        style: labelStyle,
                      ),
                    ),
                ],
              ),
            );
          },
        ),
      ],
    );
  }
}

/// Les libelles poses sous [count] barres : leur indice et leur bord gauche.
///
/// UN LIBELLE SUR N, ET N DEPEND DE LA LARGEUR. Au-dela de douze barres,
/// six libelles au plus : trente « 14/09 » ne se lisent pas. Et jamais deux
/// libelles a moins de [gap] l'un de l'autre, y compris le dernier, que le
/// bord droit repousse vers son voisin.
List<({int index, double left})> placeBarLabels({
  required int count,
  required double width,
  required double labelWidth,
  double gap = WoussonSpacing.sm,
}) {
  if (count <= 0 || width <= 0) return const <({int index, double left})>[];

  final bar = width / count;
  final fit = ((labelWidth + gap) / bar).ceil();
  final sparse = count > 12 ? (count / 6).ceil() : 1;
  final step = fit > sparse ? fit : sparse;
  final maxLeft = width > labelWidth ? width - labelWidth : 0.0;

  final placed = <({int index, double left})>[];
  var right = double.negativeInfinity;
  for (var i = 0; i < count; i += step) {
    final left = (i * bar + bar / 2 - labelWidth / 2).clamp(0.0, maxLeft);
    if (left < right + gap) continue;
    placed.add((index: i, left: left));
    right = left + labelWidth;
  }
  return placed;
}

/// Libelle court d'une periode, adapte a sa maille.
///
/// « 14/03 » pour un jour, « mars » pour un mois, « 2026 » pour une annee.
/// Une date complete sous chaque barre serait illisible a douze barres.
String shortPeriodLabel(PeriodBounds bounds, PeriodGrain grain) {
  final start = bounds.start;

  return switch (grain) {
    PeriodGrain.day =>
      '${start.day.toString().padLeft(2, '0')}/'
          '${start.month.toString().padLeft(2, '0')}',
    PeriodGrain.month =>
      (englishNumbers ? _monthsEnglish : _months)[start.month - 1],
    PeriodGrain.year => '${start.year}',
  };
}

const List<String> _monthsEnglish = <String>[
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

const List<String> _months = <String>[
  'jan',
  'fév',
  'mar',
  'avr',
  'mai',
  'juin',
  'juil',
  'aoû',
  'sep',
  'oct',
  'nov',
  'déc',
];

/// Montant avec sa devise. JAMAIS un montant nu.
///
/// `docs/finance-billing.md` : un montant sans devise finit par etre
/// additionne avec un autre, et le total est faux sans que rien ne le
/// signale.
String formatAmount(double amount, String currency) =>
    '${formatAmountValue(amount, currency)} $currency';

/// Le montant seul, quand sa devise est nommee a cote. Deux decimales en
/// euros et en dollars, aucune en francs.
String formatAmountValue(double amount, String currency) {
  final decimals = currencyDecimals(currency);
  return decimals == 0
      ? formatInteger(amount)
      : formatDecimal(amount, decimals);
}
