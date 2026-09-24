import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/wousson_colors.dart';
import '../../../core/i18n/l10n.dart';
import '../../insights/presentation/metric_widgets.dart' show formatAmount;
import '../domain/finance.dart';

/// Le total confirme de la periode, en tete d'une liste.
///
/// UNE LIGNE PAR DEVISE, jamais une somme entre elles. Un echec de lecture
/// le dit : un total absent qui s'afficherait « 0 » mentirait.
class PeriodTotal extends StatelessWidget {
  const PeriodTotal({required this.totals, super.key});

  final AsyncValue<List<CurrencyTotal>> totals;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: WoussonColors.blueLight,
    );

    return totals.when(
      loading: () => Text(context.l10n.finTotalLoading, style: muted),
      error: (_, _) => Text(context.l10n.finTotalUnavailable, style: muted),
      data: (rows) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(context.l10n.finTotalConfirmed, style: muted),
          if (rows.isEmpty)
            Text(context.l10n.finTotalNone, style: theme.textTheme.titleMedium)
          else
            for (final row in rows)
              Text(
                formatAmount(row.amount, row.currency),
                style: theme.textTheme.titleMedium,
              ),
        ],
      ),
    );
  }
}
