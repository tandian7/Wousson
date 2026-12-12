import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../app/theme/wousson_colors.dart';
import '../../../app/theme/wousson_theme.dart';
import '../../../core/errors/user_message.dart';
import '../../../core/i18n/l10n.dart';
import '../../../shared/widgets/wousson_button.dart';
import '../../../shared/widgets/wousson_date_field.dart';
import '../../../shared/widgets/wousson_notification.dart';
import '../../../shared/widgets/wousson_text_field.dart';
import '../../insights/presentation/insights_providers.dart';
import '../domain/livestock_category.dart';
import '../domain/livestock_event.dart';
import 'category_choice.dart';
import 'livestock_providers.dart';

/// Mise en place du cheptel.
///
/// C'EST L'EVENEMENT FONDATEUR. `docs/architecture/ADR-003` interdit de
/// stocker un effectif : il n'existe que comme somme d'evenements, et
/// celui-ci est le premier. Une ferme sans mise en place a un effectif de
/// zero, ce qui n'est pas « inconnu » mais « toutes les poules sont
/// mortes ».
///
/// UNE SEULE PAR FERME. L'index `livestock_events_one_initial_per_farm`
/// refuse la seconde : recevoir d'autres poules plus tard est un arrivage
/// ordinaire, pas une nouvelle mise en place.
///
/// L'ECLOSION EST DEMANDEE ICI, et c'est elle qui donne l'age du cheptel.
/// Sans elle, un taux de ponte reste un nombre sans interpretation : 60 %
/// a 25 semaines est faible, a 75 semaines c'est normal.
class InitialArrivalSheet extends ConsumerStatefulWidget {
  const InitialArrivalSheet({
    required this.farmId,
    this.initialCategory = LivestockCategory.layer,
    super.key,
  });

  final String farmId;

  /// Choix propose d'abord ; il reste modifiable.
  final LivestockCategory initialCategory;

  @override
  ConsumerState<InitialArrivalSheet> createState() =>
      _InitialArrivalSheetState();
}

class _InitialArrivalSheetState extends ConsumerState<InitialArrivalSheet> {
  final _countController = TextEditingController();
  final _breedController = TextEditingController();

  DateTime _startedOn = DateTime.now();
  DateTime? _hatchDate;
  late LivestockCategory _category = widget.initialCategory;
  bool _submitting = false;
  String? _error;

  @override
  void dispose() {
    _countController.dispose();
    _breedController.dispose();
    super.dispose();
  }

  int? get _count => int.tryParse(_countController.text.trim());

  Future<void> _submit() async {
    // `context` designe plus bas le contexte utilisateur : les textes se
    // lisent ici, sur celui du widget.
    final l10n = this.context.l10n;
    final count = _count;
    if (count == null || count <= 0) {
      setState(() => _error = l10n.lsHowManyArrive(_category.manyIn(l10n)));
      return;
    }

    final context = ref.read(userContextProvider).value;
    final organizationId = context?.organizationId;
    if (organizationId == null) {
      setState(() => _error = l10n.prodOrgUnknown);
      return;
    }

    setState(() {
      _submitting = true;
      _error = null;
    });

    try {
      await ref
          .read(livestockRepositoryProvider)
          .recordInitialArrival(
            organizationId: organizationId,
            farmId: widget.farmId,
            category: _category,
            count: count,
            occurredOn: _startedOn,
            breed: _breedController.text.trim().isEmpty
                ? null
                : _breedController.text.trim(),
            hatchDate: _hatchDate,
          );

      ref
        ..invalidate(farmPopulationProvider(widget.farmId))
        ..invalidate(livestockEventsProvider(widget.farmId))
        ..invalidate(livestockMetricsProvider);

      if (!mounted) return;
      Navigator.of(this.context).pop();
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _error = describeFailure(
          error,
          action: l10n.lsPlacementFailedAction,
        ).message;
      });
    }
  }

  Future<void> _pickDate({
    required DateTime initial,
    required ValueChanged<DateTime> onPicked,
  }) async {
    final picked = await showWoussonDatePicker(
      context: context,
      initialDate: initial,
      // AUCUNE LIMITE VERS LE PASSE. Une ferme qui reprend son cahier
      // declare le cheptel avant la production qu'il a pondue ; borner ce
      // calendrier plus haut que les autres rendait la mise en place
      // impossible a dater.
      firstDate: woussonCalendarFloor,
      lastDate: DateTime.now(),
      errorInvalidText: context.l10n.dateInFutureRefused,
    );
    if (picked != null) onPicked(productionDay(picked));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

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
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(switch (_category) {
              LivestockCategory.layer => context.l10n.lsPlacementLayers,
              LivestockCategory.chick => context.l10n.lsPlacementChicks,
            }, style: theme.textTheme.titleMedium),
            const SizedBox(height: WoussonSpacing.lg),

            CategoryChoice(
              value: _category,
              enabled: !_submitting,
              onChanged: (value) =>
                  setState(() => _category = value ?? LivestockCategory.layer),
            ),
            const SizedBox(height: WoussonSpacing.lg),

            WoussonTextField.number(
              label: context.l10n.lsNumberOf(_category.manyIn(context.l10n)),
              controller: _countController,
              enabled: !_submitting,
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: WoussonSpacing.md),

            WoussonTextField(
              label: context.l10n.lsBreed,
              helper: context.l10n.lsBreedHint,
              controller: _breedController,
              enabled: !_submitting,
            ),
            const SizedBox(height: WoussonSpacing.md),

            _DateRow(
              label: context.l10n.lsPlacementDate,
              value: _startedOn,
              enabled: !_submitting,
              onTap: () => _pickDate(
                initial: _startedOn,
                onPicked: (d) => setState(() => _startedOn = d),
              ),
            ),
            const SizedBox(height: WoussonSpacing.sm),

            _DateRow(
              label: context.l10n.lsHatchDate,
              helper: context.l10n.lsHatchHint,
              value: _hatchDate,
              enabled: !_submitting,
              onTap: () => _pickDate(
                initial: _hatchDate ?? _startedOn,
                onPicked: (d) => setState(() => _hatchDate = d),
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
            WoussonButton.primary(
              label: context.l10n.commonSave,
              expanded: true,
              loading: _submitting,
              onPressed: _submitting || (_count ?? 0) <= 0 ? null : _submit,
            ),
          ],
        ),
      ),
    );
  }
}

class _DateRow extends StatelessWidget {
  const _DateRow({
    required this.label,
    required this.value,
    required this.enabled,
    required this.onTap,
    this.helper,
  });

  final String label;
  final String? helper;
  final DateTime? value;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return InkWell(
      onTap: enabled ? onTap : null,
      borderRadius: WoussonRadius.controlBorder,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: WoussonSpacing.sm),
        child: Row(
          children: <Widget>[
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(label, style: theme.textTheme.bodyMedium),
                  if (helper != null)
                    Text(
                      helper!,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: WoussonColors.textMuted,
                      ),
                    ),
                ],
              ),
            ),
            Text(
              // « Non renseignee » plutot qu'une date d'aujourd'hui posee
              // par defaut : une eclosion inventee donnerait un age faux,
              // et un age faux fait mal juger un taux de ponte.
              value == null ? context.l10n.lsNotProvidedFem : _format(value!),
              style: theme.textTheme.bodyMedium?.copyWith(
                color: value == null
                    ? WoussonColors.textMuted
                    : WoussonColors.bluePrimary,
              ),
            ),
            const Icon(
              Icons.calendar_today_outlined,
              size: 18,
              color: WoussonColors.textMuted,
            ),
          ],
        ),
      ),
    );
  }

  static String _format(DateTime date) =>
      '${date.day.toString().padLeft(2, '0')}/'
      '${date.month.toString().padLeft(2, '0')}/${date.year}';
}
