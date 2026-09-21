import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../app/theme/wousson_colors.dart';
import '../../../app/theme/wousson_theme.dart';
import '../../../core/errors/user_message.dart';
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
/// UN GESTE, JAMAIS UN AGE. Seul l'eleveur sait combien ont survecu
/// jusqu'a la ponte, et quand elles ont commence. Rien ne bascule tout
/// seul a dix-huit semaines (ADR-021).
///
/// LE TOTAL NE BOUGE PAS. Les poussins passent d'une carte a l'autre ; le
/// taux de ponte les compte a partir du jour choisi.
///
/// LA CLE D'IDEMPOTENCE EST FIXEE A L'OUVERTURE, et non a l'envoi. Si le
/// reseau coupe apres que le serveur a ecrit, le second appui rejoue la
/// meme mise en ponte au lieu d'en creer une seconde.
///
/// EXIGE LE RESEAU (ADR-008). Le serveur refuse une quantite superieure
/// aux poussins disponibles, une date future ou un mois clos, et c'est son
/// message qui s'affiche.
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

      // Le taux de mortalite du mois et le taux de ponte changent de
      // denominateur : toutes les lectures de periode se relisent.
      ref
        ..invalidate(farmPopulationProvider(widget.farmId))
        ..invalidate(livestockEventsProvider(widget.farmId))
        ..invalidate(livestockMetricsProvider)
        ..invalidate(productionMetricsProvider);

      if (!mounted) return;
      Navigator.of(context).pop(
        '${LivestockCategory.chick.count(quantity)} mis en ponte. '
        'Pondeuses : ${population.layers}.',
      );
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _error = describeFailure(
          error,
          action: 'La mise en ponte n’a pas pu être enregistrée.',
        ).message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final population = ref.watch(farmPopulationProvider(widget.farmId)).value;
    final chicks = population?.chicks ?? 0;

    // Toute la bande par defaut : c'est le cas courant, on met en ponte
    // ce qui reste. L'eleveur baisse s'il en garde une partie.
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
            Text('Mettre en ponte', style: theme.textTheme.titleMedium),
            const SizedBox(height: WoussonSpacing.xs),
            Text(
              population == null
                  ? 'Les poussins rejoignent les pondeuses.'
                  : '${LivestockCategory.chick.count(chicks)} présents, '
                        '${LivestockCategory.layer.count(population.layers)}.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: WoussonColors.blueLight,
              ),
            ),
            const SizedBox(height: WoussonSpacing.lg),

            WoussonDateField(
              label: 'Jour de la mise en ponte',
              value: _occurredOn,
              enabled: !_submitting,
              onPicked: (day) => setState(() => _occurredOn = day),
            ),
            const SizedBox(height: WoussonSpacing.lg),

            WoussonCounter(
              label: 'Combien de poussins passent en ponte',
              value: quantity,
              minimum: 1,
              // Plafond indicatif : le serveur verifie aussi les
              // mortalites posterieures a la date choisie.
              maximum: chicks < 1 ? 1 : chicks,
              enabled: !_submitting && chicks > 0,
              onChanged: (value) => setState(() => _quantity = value),
            ),
            const SizedBox(height: WoussonSpacing.md),
            Text(
              'Le taux de ponte les comptera à partir de ce jour.',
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
              label: 'Mettre en ponte',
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
