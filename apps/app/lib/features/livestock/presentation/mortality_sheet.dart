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
import 'category_choice.dart';
import 'livestock_providers.dart';

/// Declaration de mortalite.
///
/// GESTE DE TERRAIN : gros boutons, pas de clavier obligatoire, une
/// seule action principale. `docs/roles-access.md` le demande nommement, et
/// la raison est concrete, on saisit debout, dans un poulailler, parfois
/// sous la pluie.
///
/// PLUS DE CHOIX DE LOT (ADR-009). La ferme porte le cheptel : on compte
/// les poules mortes et on declare, sans designer quoi que ce soit.
///
/// ON NE PERD PAS PLUS DE POULES QU'IL N'Y EN A. Le compteur est plafonne
/// par l'effectif : le serveur laisserait passer, et l'effectif deviendrait
/// negatif, ce qui n'a aucun sens et se propagerait a tous les taux.
///
/// EXIGE LE RESEAU (ADR-008). La declaration part directement dans
/// PostgreSQL, et l'effectif confirme est celui que le serveur renvoie. En
/// echange, ce qu'on lit apres la saisie est vrai.
class MortalitySheet extends ConsumerStatefulWidget {
  const MortalitySheet({required this.farmId, super.key});

  final String farmId;

  @override
  ConsumerState<MortalitySheet> createState() => _MortalitySheetState();
}

class _MortalitySheetState extends ConsumerState<MortalitySheet> {
  int _quantity = 1;
  String? _cause;

  /// Le choix n'apparait que si la ferme a des poussins.
  LivestockCategory _category = LivestockCategory.layer;

  /// Le jour de la mortalite, pas celui de la saisie.
  ///
  /// QUI REVIENT DE TROIS JOURS DE BROUSSE doit pouvoir declarer ce qu'il
  /// a constate lundi. La collecte se rattrape deja ; sans cette date, les
  /// mortalites tombaient toutes au jour du retour, et le taux du lundi
  /// restait faux pour toujours.
  DateTime _occurredOn = productionDay(DateTime.now());

  bool _submitting = false;
  String? _error;

  Future<void> _submit() async {
    final organizationId = ref.read(userContextProvider).value?.organizationId;
    if (organizationId == null) {
      setState(() => _error = context.l10n.prodOrgUnknown);
      return;
    }

    setState(() {
      _submitting = true;
      _error = null;
    });

    try {
      final population = await ref
          .read(livestockRepositoryProvider)
          .recordEvent(
            organizationId: organizationId,
            farmId: widget.farmId,
            category: _category,
            type: LivestockEventType.mortality,
            quantity: _quantity,
            occurredOn: _occurredOn,
            notes: _cause,
          );

      // L'effectif affiche ailleurs vient de la meme vue : sans cela, le
      // cheptel continuerait d'annoncer le nombre d'avant la declaration.
      ref
        ..invalidate(farmPopulationProvider(widget.farmId))
        ..invalidate(livestockEventsProvider(widget.farmId))
        ..invalidate(livestockMetricsProvider);

      if (!mounted) return;
      Navigator.of(context).pop(
        context.l10n.lsRemaining(
          _category.countIn(population.countOf(_category), context.l10n),
        ),
      );
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _error = describeFailure(
          error,
          action: context.l10n.lsMortalityFailedAction,
        ).message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final population = ref.watch(farmPopulationProvider(widget.farmId)).value;

    // Vide si la lecture echoue. La feuille reste utilisable : la cause est
    // facultative, une mortalite se declare sans elle.
    final causes = ref.watch(mortalityCausesProvider).value ?? const <String>[];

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
              context.l10n.lsDeclareMortality,
              style: theme.textTheme.titleMedium,
            ),
            if (population != null) ...<Widget>[
              const SizedBox(height: WoussonSpacing.xs),
              Text(
                context.l10n.lsPresent(
                  _category.countIn(
                    population.countOf(_category),
                    context.l10n,
                  ),
                ),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: WoussonColors.textMuted,
                ),
              ),
            ],
            const SizedBox(height: WoussonSpacing.lg),

            if (population?.hasChicks ?? false) ...<Widget>[
              CategoryChoice(
                value: _category,
                enabled: !_submitting,
                onChanged: (value) => setState(() {
                  _category = value ?? LivestockCategory.layer;
                  _quantity = 1;
                }),
              ),
              const SizedBox(height: WoussonSpacing.lg),
            ],

            WoussonDateField(
              label: context.l10n.lsMortalityDay,
              value: _occurredOn,
              enabled: !_submitting,
              onPicked: (day) => setState(() => _occurredOn = day),
            ),
            const SizedBox(height: WoussonSpacing.lg),

            WoussonCounter(
              label: switch (_category) {
                LivestockCategory.layer => context.l10n.lsHowManyLayersDied,
                LivestockCategory.chick => context.l10n.lsHowManyChicksDied,
              },
              value: _quantity,
              // Declarer zero mortalite n'est pas une declaration.
              minimum: 1,
              maximum: population?.countOf(_category) ?? 9999,
              enabled: !_submitting,
              onChanged: (value) => setState(() => _quantity = value),
            ),

            // Les causes viennent de la base, par organisation. Une liste
            // vide n'empeche PAS de declarer : la cause est un complement
            // utile, jamais une condition. Une poule morte se constate ;
            // savoir pourquoi vient parfois plus tard.
            if (causes.isNotEmpty) ...<Widget>[
              const SizedBox(height: WoussonSpacing.lg),
              Text(
                context.l10n.lsSuspectedCause,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: WoussonColors.textMuted,
                ),
              ),
              const SizedBox(height: WoussonSpacing.sm),
              Wrap(
                spacing: WoussonSpacing.sm,
                runSpacing: WoussonSpacing.sm,
                children: <Widget>[
                  for (final cause in causes)
                    ChoiceChip(
                      label: Text(cause),
                      selected: _cause == cause,
                      onSelected: _submitting
                          ? null
                          : (picked) =>
                                setState(() => _cause = picked ? cause : null),
                    ),
                ],
              ),
            ],

            if (_error != null) ...<Widget>[
              const SizedBox(height: WoussonSpacing.md),
              WoussonNotification.error(
                message: _error!,
                onDismiss: () => setState(() => _error = null),
              ),
            ],

            const SizedBox(height: WoussonSpacing.xl),
            WoussonButton.action(
              label: context.l10n.lsDeclare,
              icon: Icons.check,
              expanded: true,
              loading: _submitting,
              onPressed: _submitting ? null : _submit,
            ),
          ],
        ),
      ),
    );
  }
}
