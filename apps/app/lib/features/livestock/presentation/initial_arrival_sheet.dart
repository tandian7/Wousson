import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../app/theme/wousson_colors.dart';
import '../../../app/theme/wousson_theme.dart';
import '../../../shared/widgets/wousson_button.dart';
import '../../../shared/widgets/wousson_notification.dart';
import '../../../shared/widgets/wousson_text_field.dart';
import '../domain/livestock_event.dart';
import 'livestock_providers.dart';

/// Mise en place du cheptel.
///
/// C'EST L'EVENEMENT FONDATEUR. `docs/architecture/ADR-003` interdit de
/// stocker un effectif : il n'existe que comme somme d'evenements, et
/// celui-ci est le premier. Une ferme sans mise en place a un effectif de
/// zero -- ce qui n'est pas « inconnu » mais « toutes les poules sont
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
  const InitialArrivalSheet({required this.farmId, super.key});

  final String farmId;

  @override
  ConsumerState<InitialArrivalSheet> createState() =>
      _InitialArrivalSheetState();
}

class _InitialArrivalSheetState extends ConsumerState<InitialArrivalSheet> {
  final _countController = TextEditingController();
  final _breedController = TextEditingController();

  DateTime _startedOn = DateTime.now();
  DateTime? _hatchDate;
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
    final count = _count;
    if (count == null || count <= 0) {
      setState(() => _error = 'Indiquez le nombre de poules mises en place.');
      return;
    }

    final context = ref.read(userContextProvider).value;
    final organizationId = context?.organizationId;
    if (organizationId == null) {
      setState(() => _error = 'Votre organisation n a pas pu etre determinee.');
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
            count: count,
            occurredOn: _startedOn,
            breed: _breedController.text.trim().isEmpty
                ? null
                : _breedController.text.trim(),
            hatchDate: _hatchDate,
          );

      ref
        ..invalidate(farmPopulationProvider(widget.farmId))
        ..invalidate(livestockEventsProvider(widget.farmId));

      if (!mounted) return;
      Navigator.of(this.context).pop();
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _error = 'La mise en place n a pas pu etre enregistree. $error';
      });
    }
  }

  Future<void> _pickDate({
    required DateTime initial,
    required ValueChanged<DateTime> onPicked,
  }) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      // Deux ans en arriere : une poule pondeuse depasse rarement cet age,
      // et une date plus ancienne serait presque toujours une faute de
      // frappe.
      firstDate: DateTime.now().subtract(const Duration(days: 730)),
      lastDate: DateTime.now(),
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
            Text(
              'Mise en place du cheptel',
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: WoussonSpacing.xs),
            Text(
              'Le nombre de poules a l arrivee. Tout se compte a partir de '
              'la : mortalites, reformes et taux de ponte.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: WoussonColors.blueLight,
              ),
            ),
            const SizedBox(height: WoussonSpacing.lg),

            WoussonTextField.number(
              label: 'Nombre de poules',
              controller: _countController,
              enabled: !_submitting,
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: WoussonSpacing.md),

            WoussonTextField(
              label: 'Race',
              helper: 'Facultatif. Par exemple : Isa Brown.',
              controller: _breedController,
              enabled: !_submitting,
            ),
            const SizedBox(height: WoussonSpacing.md),

            _DateRow(
              label: 'Date de mise en place',
              value: _startedOn,
              enabled: !_submitting,
              onTap: () => _pickDate(
                initial: _startedOn,
                onPicked: (d) => setState(() => _startedOn = d),
              ),
            ),
            const SizedBox(height: WoussonSpacing.sm),

            _DateRow(
              label: 'Date d eclosion',
              helper:
                  'Donne l age du cheptel, qui interprete le taux de ponte.',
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
              label: 'Enregistrer',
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
                        color: WoussonColors.blueLight,
                      ),
                    ),
                ],
              ),
            ),
            Text(
              // « Non renseignee » plutot qu'une date d'aujourd'hui posee
              // par defaut : une eclosion inventee donnerait un age faux,
              // et un age faux fait mal juger un taux de ponte.
              value == null ? 'Non renseignee' : _format(value!),
              style: theme.textTheme.bodyMedium?.copyWith(
                color: value == null
                    ? WoussonColors.blueLight
                    : WoussonColors.bluePrimary,
              ),
            ),
            const Icon(
              Icons.calendar_today_outlined,
              size: 18,
              color: WoussonColors.blueLight,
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
