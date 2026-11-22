import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../app/theme/wousson_colors.dart';
import '../../../app/theme/wousson_theme.dart';
import '../../../core/errors/user_message.dart';
import '../../../core/i18n/l10n.dart';
import '../../../shared/utils/french_number.dart';
import '../../../shared/widgets/wousson_button.dart';
import '../../../shared/widgets/wousson_card.dart';
import '../../../shared/widgets/wousson_counter.dart';
import '../../../shared/widgets/wousson_date_field.dart';
import '../../../shared/widgets/wousson_notification.dart';
// La cloture est prononcee depuis les finances, mais elle ferme les six
// tables datees (ADR-016) : la collecte en fait partie.
import '../../finance/domain/period_closure.dart';
import '../../finance/presentation/finance_providers.dart';
import '../../insights/presentation/insights_providers.dart';
import '../../inventory/presentation/inventory_providers.dart'
    show invalidateStock;
import '../../livestock/presentation/livestock_providers.dart';
import '../data/collections_repository.dart';
import '../domain/egg_collection.dart';
import 'collection_labels.dart';
import 'collection_providers.dart';

/// Nouvelle collecte.
///
/// LA SAISIE LA PLUS IMPORTANTE DU PRODUIT. C'est ici que naissent les
/// donnees dont tout le reste depend : le taux de ponte, le cout par
/// alveole, la marge, tout remonte a ce que le gestionnaire compte.
///
/// UNE PAR FERME ET PAR JOUR (ADR-009). Pas d'heure imposee : on ramasse
/// quand on ramasse. La seule regle est qu'il n'y en a qu'une, et
/// c'est la contrainte `egg_collections_one_per_day` qui la tient, pas
/// cette feuille, qui se contente de le dire avant et apres.
///
/// TROIS CONTRAINTES, toutes tirees de `docs/roles-access.md` :
///
///   * l'unite ALVEOLE vient avant l'unite oeuf, parce que c'est ainsi
///     qu'on compte reellement dans un poulailler ;
///   * aucun clavier : des compteurs a gros boutons ;
///   * une seule action principale.
///
/// EXIGE LE RESEAU (ADR-008). La saisie va directement dans PostgreSQL. Le
/// bouton attend donc la reponse, et ce qu'il confirme ensuite est acquis,
/// non « en attente ».
///
/// RENVOIE UN MESSAGE DE CONFIRMATION a l'ecran appelant, et se ferme.
/// Rester ouverte apres l'enregistrement inviterait a recompter une
/// journee que la contrainte refuserait.
class CollectionSheet extends ConsumerStatefulWidget {
  const CollectionSheet({required this.farmId, super.key});

  final String farmId;

  @override
  ConsumerState<CollectionSheet> createState() => _CollectionSheetState();
}

class _CollectionSheetState extends ConsumerState<CollectionSheet> {
  int _trays = 0;
  int _units = 0;
  int _broken = 0;
  int _dirty = 0;
  bool _submitting = false;
  String? _error;

  /// Journee saisie. Aujourd'hui par defaut, mais RATTRAPABLE.
  ///
  /// L'ecran imposait la date du jour. Une journee manquee, maladie,
  /// deplacement, telephone decharge, ne s'enregistrait plus jamais, et
  /// le taux de ponte gardait un trou definitif que personne ne savait
  /// expliquer.
  DateTime _day = productionDay(DateTime.now());

  int get _total => _trays * 30 + _units;

  bool get _isToday {
    final today = productionDay(DateTime.now());
    return _day.year == today.year &&
        _day.month == today.month &&
        _day.day == today.day;
  }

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
      final saved = await ref
          .read(collectionsRepositoryProvider)
          .record(
            organizationId: organizationId,
            farmId: widget.farmId,
            day: _day,
            trays: _trays,
            units: _units,
            broken: _broken,
            dirty: _dirty,
          );

      // L'historique vient du serveur : sans cette relecture, l'ecran
      // appelant reproposerait de saisir ce qui vient de l'etre.
      // Le cout d'une alveole divise par les oeufs : il change avec eux.
      ref
        ..invalidate(recentCollectionsProvider(widget.farmId))
        ..invalidate(productionCostProvider);
      // La collecte sort la ration du jour (ADR-047) et efface l'alerte
      // « Collecte non saisie » : stock et alertes se relisent.
      invalidateStock(ref, widget.farmId);

      if (!mounted) return;
      Navigator.of(context).pop(context.l10n.prodEggsSaved(saved.totalEggs));
    } on CollectionAlreadyRecorded catch (conflict) {
      // Pas un doublon technique : quelqu'un d'autre a deja compte
      // aujourd'hui. On le dit, on ne tranche pas a sa place.
      //
      // Ce qu'on affiche depend de ce qu'on a pu relire : apres une course
      // perdue, la collecte gagnante n'est pas toujours lisible.
      ref.invalidate(recentCollectionsProvider(widget.farmId));

      if (!mounted) return;
      final existing = conflict.existing;
      final l10n = context.l10n;
      setState(() {
        _submitting = false;
        _error = switch ((existing, _isToday)) {
          (null, true) => l10n.prodAlreadyTodayNoCount,
          (null, false) => l10n.prodAlreadyThatDayNoCount,
          (final e?, true) => l10n.prodAlreadyToday(e.totalEggs),
          (final e?, false) => l10n.prodAlreadyThatDay(e.totalEggs),
        };
      });
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _error = describeFailure(
          error,
          action: context.l10n.prodSaveFailedAction,
        ).message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final existing = ref
        .watch(collectionOnDayProvider(CollectionDay(widget.farmId, _day)))
        .value;
    final monthClosed = ref
        .watch(closureCalendarProvider(widget.farmId))
        .isClosed(_day);

    return Padding(
      padding: EdgeInsets.only(
        left: WoussonSpacing.lg,
        right: WoussonSpacing.lg,
        top: WoussonSpacing.lg,
        bottom: MediaQuery.of(context).viewInsets.bottom + WoussonSpacing.lg,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              context.l10n.prodNewCollection,
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: WoussonSpacing.lg),

            _DayPicker(
              day: _day,
              enabled: !_submitting,
              onPicked: (day) => setState(() {
                _day = day;
                _error = null;
              }),
            ),
            const SizedBox(height: WoussonSpacing.lg),

            // LE MOIS CLOS PASSE AVANT LE RESTE. La cloture ferme aussi la
            // collecte (ADR-016) : le dire ici evite de compter pour rien,
            // puis de recevoir un refus pris pour une panne.
            if (monthClosed)
              _MonthClosed(day: _day)
            // Le jour est deja enregistre : on ne propose pas de recompter.
            // Une seconde saisie serait refusee par la contrainte « une par
            // ferme et par jour », et on aurait compte pour rien.
            else if (existing != null)
              _AlreadyRecorded(collection: existing)
            else
              ..._form(),
          ],
        ),
      ),
    );
  }

  List<Widget> _form() {
    final theme = Theme.of(context);

    return <Widget>[
      // L'alveole d'abord : c'est l'unite de terrain.
      WoussonCounter(
        label: context.l10n.prodTraysOf30,
        value: _trays,
        enabled: !_submitting,
        onChanged: (value) => setState(() => _trays = value),
      ),
      const SizedBox(height: WoussonSpacing.lg),
      WoussonCounter(
        label: context.l10n.prodLooseEggs,
        value: _units,
        // Au-dela de 29, c'est une alveole de plus. Le plafond evite une
        // saisie qui, une fois totalisee, ne correspondrait plus a ce qu'on
        // a devant soi.
        maximum: 29,
        enabled: !_submitting,
        onChanged: (value) => setState(() => _units = value),
      ),

      const SizedBox(height: WoussonSpacing.lg),
      WoussonCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Row(
              children: <Widget>[
                Text(
                  context.l10n.prodTotal,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: WoussonColors.textMuted,
                  ),
                ),
                const Spacer(),
                Text(
                  context.l10n.prodEggs(formatInteger(_total)),
                  style: theme.textTheme.headlineSmall?.copyWith(
                    color: WoussonColors.bluePrimary,
                  ),
                ),
              ],
            ),
            // Le taux de ponte, tout de suite. C'est le seul chiffre qui
            // dise si la journee est normale, 907 oeufs ne veut
            // rien dire, 85 % si.
            _LayingRate(farmId: widget.farmId, eggs: _total),
          ],
        ),
      ),

      const SizedBox(height: WoussonSpacing.lg),
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Expanded(
            child: WoussonCounter(
              label: context.l10n.prodBroken,
              value: _broken,
              size: WoussonCounterSize.compact,
              maximum: _total,
              enabled: !_submitting,
              onChanged: (value) => setState(() => _broken = value),
            ),
          ),
          const SizedBox(width: WoussonSpacing.md),
          Expanded(
            child: WoussonCounter(
              label: context.l10n.prodDirty,
              value: _dirty,
              size: WoussonCounterSize.compact,
              maximum: _total - _broken,
              enabled: !_submitting,
              onChanged: (value) => setState(() => _dirty = value),
            ),
          ),
        ],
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
        label: context.l10n.commonSave,
        icon: Icons.check,
        expanded: true,
        loading: _submitting,
        // Une collecte vide est une saisie erronee, pas une journee sans
        // ponte : le bouton reste inerte tant que rien n'est compte.
        onPressed: _submitting || _total == 0 ? null : _submit,
      ),
    ];
  }
}

/// Taux de ponte de la saisie en cours.
class _LayingRate extends ConsumerWidget {
  const _LayingRate({required this.farmId, required this.eggs});

  final String farmId;
  final int eggs;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (eggs == 0) return const SizedBox.shrink();

    final population = ref.watch(farmPopulationProvider(farmId)).value;
    final rate = population?.layingRate(eggs);

    // Sans pondeuse, pas de taux ; la collecte s'enregistre quand meme.
    if (population != null && population.layers == 0) {
      return Padding(
        padding: const EdgeInsets.only(top: WoussonSpacing.xs),
        child: Text(
          context.l10n.prodNoLayers,
          style: Theme.of(
            context,
          ).textTheme.bodySmall?.copyWith(color: WoussonColors.textMuted),
        ),
      );
    }

    // Sans effectif connu, aucun taux. On n'en invente pas un : « 0 % »
    // laisserait croire a une catastrophe alors qu'on ne sait simplement
    // pas combien il y a de poules.
    if (rate == null) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(top: WoussonSpacing.xs),
      child: Text(
        context.l10n.prodLayingRateOf(
          formatDecimal(rate, 1),
          formatInteger(population!.layers),
        ),
        style: Theme.of(
          context,
        ).textTheme.bodySmall?.copyWith(color: WoussonColors.textMuted),
      ),
    );
  }
}

/// Choix de la journee saisie.
///
/// AUJOURD'HUI PAR DEFAUT, ET C'EST LE CAS COURANT. Le selecteur ne sert
/// qu'au rattrapage, une journee manquee pour cause de maladie, de
/// deplacement ou de telephone decharge. Sans lui, ce trou dans le taux de
/// ponte restait definitif.
///
/// PAS DE DATE FUTURE : on ne ramasse pas les oeufs de demain. C'est la
/// seule borne, et elle est haute : vers le passe, le calendrier est ouvert
/// (ADR-015).
class _DayPicker extends StatelessWidget {
  const _DayPicker({
    required this.day,
    required this.enabled,
    required this.onPicked,
  });

  final DateTime day;
  final bool enabled;
  final ValueChanged<DateTime> onPicked;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final today = productionDay(DateTime.now());
    final isToday =
        day.year == today.year &&
        day.month == today.month &&
        day.day == today.day;

    return InkWell(
      onTap: enabled ? () => _pick(context) : null,
      borderRadius: WoussonRadius.controlBorder,
      child: Container(
        padding: const EdgeInsets.all(WoussonSpacing.md),
        decoration: BoxDecoration(
          // Un aplat rouge quand la date n'est pas celle du jour : c'est le
          // seul moment ou il faut remarquer qu'on ne saisit pas pour
          // aujourd'hui.
          color: isToday ? WoussonColors.white : WoussonColors.redAccent,
          borderRadius: WoussonRadius.controlBorder,
          border: Border.all(
            color: isToday ? WoussonColors.border : WoussonColors.redAccent,
          ),
        ),
        child: Row(
          children: <Widget>[
            Icon(
              Icons.calendar_today_outlined,
              size: 18,
              color: isToday ? WoussonColors.bluePrimary : WoussonColors.white,
            ),
            const SizedBox(width: WoussonSpacing.sm),
            Expanded(
              child: Text(
                isToday
                    ? context.l10n.prodTodayCollection
                    : context.l10n.prodCatchUp(shortDate(day)),
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: isToday ? null : WoussonColors.white,
                ),
              ),
            ),
            Text(
              context.l10n.prodChange,
              style: theme.textTheme.bodySmall?.copyWith(
                color: isToday ? WoussonColors.textMuted : WoussonColors.white,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _pick(BuildContext context) async {
    final today = productionDay(DateTime.now());
    final picked = await showDatePicker(
      context: context,
      initialDate: day,
      firstDate: woussonCalendarFloor,
      lastDate: today,
    );
    if (picked != null) onPicked(productionDay(picked));
  }
}

/// Le jour choisi est deja enregistre.
/// Le mois est arrete : la journee choisie n'accepte plus rien.
///
/// ON NE DIT PAS « ERREUR ». Rien n'est casse et personne n'a rien fait de
/// mal : un mois a ete arrete, et c'est une decision, pas une panne. La
/// phrase indique donc aussi ce qui reste possible, changer de date,
/// et a qui s'adresser.
class _MonthClosed extends StatelessWidget {
  const _MonthClosed({required this.day});

  final DateTime day;

  @override
  Widget build(BuildContext context) {
    return WoussonNotification(
      title: context.l10n.prodMonthClosedTitle(formatMonth(day)),
      message: context.l10n.prodMonthClosedMessage,
    );
  }
}

class _AlreadyRecorded extends StatelessWidget {
  const _AlreadyRecorded({required this.collection});

  final EggCollection collection;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return WoussonCard(
      title: context.l10n.prodAlreadyTitle,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(
            context.l10n.prodEggs(formatInteger(collection.totalEggs)),
            style: theme.textTheme.headlineMedium?.copyWith(
              color: WoussonColors.bluePrimary,
            ),
          ),
          const SizedBox(height: WoussonSpacing.xs),
          Text(
            collectionBreakdown(collection, context.l10n),
            style: theme.textTheme.bodySmall?.copyWith(
              color: WoussonColors.textMuted,
            ),
          ),
          const SizedBox(height: WoussonSpacing.md),
          Text(
            context.l10n.prodOnePerDay,
            style: theme.textTheme.bodySmall?.copyWith(
              color: WoussonColors.textMuted,
            ),
          ),
        ],
      ),
    );
  }
}
