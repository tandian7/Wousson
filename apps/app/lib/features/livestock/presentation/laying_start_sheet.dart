import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../app/theme/wousson_colors.dart';
import '../../../app/theme/wousson_theme.dart';
import '../../../core/errors/user_message.dart';
import '../../../core/i18n/l10n.dart';
import '../../../shared/widgets/wousson_button.dart';
import '../../../shared/widgets/wousson_counter.dart';
import '../../../shared/widgets/wousson_date_field.dart';
import '../../../shared/widgets/wousson_notification.dart';
import '../../insights/presentation/insights_providers.dart';
import '../domain/livestock_category.dart';
import '../domain/livestock_event.dart';
import 'livestock_providers.dart';

/// Mise en ponte : des poussins deviennent des pondeuses.
///
/// La cle d'idempotence est fixee a l'ouverture : un second appui apres une
/// coupure rejoue la meme mise en ponte au lieu d'en creer une autre.
class LayingStartSheet extends ConsumerStatefulWidget {
  const LayingStartSheet({required this.farmId, super.key});

  final String farmId;

  @override
  ConsumerState<LayingStartSheet> createState() => _LayingStartSheetState();
}

class _LayingStartSheetState extends ConsumerState<LayingStartSheet> {
  late final String _operationId = ref
      .read(livestockRepositoryProvider)
      .newOperationId();

  int? _quantity;
  DateTime _occurredOn = productionDay(DateTime.now());

  bool _submitting = false;
  String? _error;

  Future<void> _submit(int quantity) async {
    setState(() {
      _submitting = true;
      _error = null;
    });

    try {
      final population = await ref
          .read(livestockRepositoryProvider)
          .recordLayingStart(
            farmId: widget.farmId,
            quantity: quantity,
            occurredOn: _occurredOn,
            operationId: _operationId,
          );

      // Les deux taux changent de denominateur.
      ref
        ..invalidate(farmPopulationProvider(widget.farmId))
        ..invalidate(livestockEventsProvider(widget.farmId))
        ..invalidate(livestockMetricsProvider)
        ..invalidate(productionMetricsProvider);

      if (!mounted) return;
      Navigator.of(context).pop(
        context.l10n.lsLayingStartSaved(
          LivestockCategory.chick.countIn(quantity, context.l10n),
          population.layers,
        ),
      );
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _error = describeFailure(
          error,
          action: context.l10n.lsLayingStartFailedAction,
        ).message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final population = ref.watch(farmPopulationProvider(widget.farmId)).value;
    final chicks = population?.chicks ?? 0;

    // Toute la bande par defaut.
    final quantity = (_quantity ?? chicks).clamp(1, chicks < 1 ? 1 : chicks);

    return Padding(
      padding: EdgeInsets.only(
        left: WoussonSpacing.lg,
        right: WoussonSpacing.lg,
        top: WoussonSpacing.lg,
        bottom: MediaQuery.viewInsetsOf(context).bottom + WoussonSpacing.lg,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              context.l10n.lsStartLaying,
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: WoussonSpacing.xs),
            Text(
              population == null
                  ? context.l10n.lsChicksJoinLayers
                  : context.l10n.lsChicksPresentAndLayers(
                      LivestockCategory.chick.countIn(chicks, context.l10n),
                      LivestockCategory.layer.countIn(
                        population.layers,
                        context.l10n,
                      ),
                    ),
              style: theme.textTheme.bodySmall?.copyWith(
                color: WoussonColors.blueLight,
              ),
            ),
            const SizedBox(height: WoussonSpacing.lg),

            WoussonDateField(
              label: context.l10n.lsLayingStartDay,
              value: _occurredOn,
              enabled: !_submitting,
              onPicked: (day) => setState(() => _occurredOn = day),
            ),
            const SizedBox(height: WoussonSpacing.lg),

            WoussonCounter(
              label: context.l10n.lsHowManyChicksMove,
              value: quantity,
              minimum: 1,
              // Indicatif : le serveur compte aussi les mortalites
              // posterieures a la date.
              maximum: chicks < 1 ? 1 : chicks,
              enabled: !_submitting && chicks > 0,
              onChanged: (value) => setState(() => _quantity = value),
            ),
            const SizedBox(height: WoussonSpacing.md),
            Text(
              context.l10n.lsLayingRateFromThatDay,
              style: theme.textTheme.bodySmall?.copyWith(
                color: WoussonColors.blueLight,
              ),
            ),

            if (_error != null) ...<Widget>[
              const SizedBox(height: WoussonSpacing.md),
              WoussonNotification.error(
                message: _error!,
                onDismiss: () => setState(() => _error = null),
              ),
            ],

            const SizedBox(height: WoussonSpacing.xl),
            WoussonButton.action(
              label: context.l10n.lsStartLaying,
              icon: Icons.egg_outlined,
              expanded: true,
              loading: _submitting,
              onPressed: _submitting || chicks <= 0
                  ? null
                  : () => _submit(quantity),
            ),
          ],
        ),
      ),
    );
  }
}
