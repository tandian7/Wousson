import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/wousson_theme.dart';
import '../../../core/i18n/l10n.dart';
import '../domain/period.dart';
import 'insights_providers.dart';

/// Choix de la maille : jour, semaine, mois, annee.
///
/// QUATRE OPTIONS, JAMAIS PLUS. Un selecteur de dates libres demanderait
/// deux calendriers et une comprehension de ce qu'est une borne incluse.
/// L'exploitant veut « ce mois-ci », pas « du 1er au 31 ».
///
/// Un `SegmentedButton` plutot qu'un menu deroulant : les quatre options
/// sont visibles d'un coup, et le passage de l'une a l'autre coute un seul
/// geste. C'est ce qui rend la comparaison naturelle.
class PeriodSelector extends ConsumerWidget {
  const PeriodSelector({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selected = ref.watch(selectedGrainProvider);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: WoussonSpacing.sm),
      child: SizedBox(
        width: double.infinity,
        child: SegmentedButton<PeriodGrain>(
          segments: <ButtonSegment<PeriodGrain>>[
            for (final grain in PeriodGrain.values)
              ButtonSegment<PeriodGrain>(
                value: grain,
                label: Text(grain.labelIn(context.l10n)),
              ),
          ],
          selected: <PeriodGrain>{selected},
          showSelectedIcon: false,
          onSelectionChanged: (choice) =>
              ref.read(selectedGrainProvider.notifier).select(choice.first),
        ),
      ),
    );
  }
}
