import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../app/theme/wousson_colors.dart';
import '../../../app/theme/wousson_theme.dart';
import '../../../shared/widgets/wousson_button.dart';
import '../../../shared/widgets/wousson_card.dart';
import '../../../shared/widgets/wousson_counter.dart';
import '../../../shared/widgets/wousson_notification.dart';
import '../../farms/presentation/current_farm_guard.dart';
import '../../livestock/presentation/livestock_providers.dart';
import '../data/collections_repository.dart';
import '../domain/egg_collection.dart';
import 'collection_providers.dart';

/// La collecte du jour.
///
/// L'ecran le plus important du produit : c'est ici que naissent les
/// donnees dont tout le reste depend. Le taux de ponte, le cout par
/// alveole, la marge -- tout remonte a ce que l'agent compte.
///
/// UNE PAR FERME ET PAR JOUR (ADR-009). Pas d'heure imposee : l'agent
/// ramasse quand il ramasse. La seule regle est qu'il n'y en a qu'une, et
/// c'est la contrainte `egg_collections_one_per_day` qui la tient.
///
/// PLUS DE CHOIX DE LOT. C'etait un geste de plus, sur un objet dont
/// l'eleveur ne parle pas. Il compte, il enregistre.
///
/// TROIS CONTRAINTES, toutes tirees de `docs/roles-access.md` :
///
///   * l'unite ALVEOLE vient avant l'unite oeuf, parce que c'est ainsi
///     qu'on compte reellement dans un poulailler ;
///   * aucun clavier : des compteurs a gros boutons ;
///   * une seule action principale.
///
/// EXIGE LE RESEAU (ADR-008). La saisie va directement dans PostgreSQL. Le
/// bouton attend donc la reponse -- et ce qu'il confirme ensuite est acquis,
/// non « en attente ».
class CollectionScreen extends ConsumerStatefulWidget {
  const CollectionScreen({super.key});

  @override
  ConsumerState<CollectionScreen> createState() => _CollectionScreenState();
}

class _CollectionScreenState extends ConsumerState<CollectionScreen> {
  int _trays = 0;
  int _units = 0;
  int _broken = 0;
  int _dirty = 0;
  bool _submitting = false;
  String? _error;
  EggCollection? _saved;

  /// Journee saisie. Aujourd'hui par defaut, mais RATTRAPABLE.
  ///
  /// L'ecran imposait la date du jour. Un agent qui manquait une journee --
  /// maladie, deplacement, telephone dechargee -- ne pouvait plus jamais
  /// l'enregistrer, et le taux de ponte gardait un trou definitif que
  /// personne ne savait expliquer.
  DateTime _day = productionDay(DateTime.now());

  int get _total => _trays * 30 + _units;

  bool get _isToday {
    final today = productionDay(DateTime.now());
    return _day.year == today.year &&
        _day.month == today.month &&
        _day.day == today.day;
  }

  void _reset() {
    _trays = 0;
    _units = 0;
    _broken = 0;
    _dirty = 0;
  }

  Future<void> _submit(String farmId) async {
    final userContext = ref.read(userContextProvider).value;
    final organizationId = userContext?.organizationId;
    if (organizationId == null) {
      setState(() => _error = 'Votre organisation n a pas pu etre determinee.');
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
            farmId: farmId,
            day: _day,
            trays: _trays,
            units: _units,
            broken: _broken,
            dirty: _dirty,
          );

      // La collecte du jour et l'historique viennent du serveur : sans
      // cela, l'ecran reproposerait de saisir ce qui vient de l'etre.
      ref.invalidate(recentCollectionsProvider(farmId));

      if (!mounted) return;
      setState(() {
        _submitting = false;
        _saved = saved;
        _reset();
      });
    } on CollectionAlreadyRecorded catch (conflict) {
      // Pas un doublon technique : quelqu'un d'autre a deja compte
      // aujourd'hui. On le dit, on ne tranche pas a sa place.
      //
      // Ce qu'on affiche depend de ce qu'on a pu relire : apres une course
      // perdue, la collecte gagnante n'est pas toujours lisible.
      ref.invalidate(recentCollectionsProvider(farmId));

      if (!mounted) return;
      final existing = conflict.existing;
      final quand = _isToday ? 'aujourd hui' : 'ce jour-la';
      setState(() {
        _submitting = false;
        _error = existing == null
            ? 'Une collecte est deja enregistree pour cette ferme $quand.'
            : 'Une collecte de ${existing.totalEggs} oeufs est deja '
                  'enregistree pour cette ferme $quand.';
      });
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _error = 'La collecte n a pas pu etre enregistree. $error';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return CurrentFarmGuard(builder: (context, farmId) => _body(farmId));
  }

  Widget _body(String farmId) {
    final existing = ref
        .watch(collectionOnDayProvider(CollectionDay(farmId, _day)))
        .value;

    return ListView(
      padding: const EdgeInsets.all(WoussonSpacing.lg),
      children: <Widget>[
        if (_saved != null) ...<Widget>[
          WoussonNotification.success(
            title: 'Collecte enregistree',
            message: '${_saved!.totalEggs} oeufs.',
            onDismiss: () => setState(() => _saved = null),
          ),
          const SizedBox(height: WoussonSpacing.lg),
        ],

        _DayPicker(
          day: _day,
          enabled: !_submitting,
          onPicked: (day) => setState(() {
            _day = day;
            _saved = null;
            _error = null;
          }),
        ),
        const SizedBox(height: WoussonSpacing.lg),

        // Le jour est deja enregistre : on ne propose pas de recompter.
        // Une seconde saisie serait refusee par la contrainte « une par
        // ferme et par jour », et l'agent aurait compte pour rien.
        if (existing != null)
          _AlreadyRecorded(collection: existing)
        else
          ..._form(farmId),

        const SizedBox(height: WoussonSpacing.xl),
        _RecentCollections(farmId: farmId),
      ],
    );
  }

  List<Widget> _form(String farmId) {
    final theme = Theme.of(context);

    return <Widget>[
      // L'alveole d'abord : c'est l'unite de terrain.
      WoussonCounter(
        label: 'Alveoles de 30 oeufs',
        value: _trays,
        enabled: !_submitting,
        onChanged: (value) => setState(() => _trays = value),
      ),
      const SizedBox(height: WoussonSpacing.lg),
      WoussonCounter(
        label: 'Oeufs a l unite',
        value: _units,
        // Au-dela de 29, c'est une alveole de plus. Le plafond evite une
        // saisie qui, une fois totalisee, ne correspondrait plus a ce que
        // l'agent a devant lui.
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
                  'Total',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: WoussonColors.blueLight,
                  ),
                ),
                const Spacer(),
                Text(
                  '$_total oeufs',
                  style: theme.textTheme.headlineSmall?.copyWith(
                    color: WoussonColors.bluePrimary,
                  ),
                ),
              ],
            ),
            // Le taux de ponte, tout de suite. C'est le seul chiffre qui
            // dise a l'agent si sa journee est normale -- 907 oeufs ne veut
            // rien dire, 85 % si.
            _LayingRate(farmId: farmId, eggs: _total),
          ],
        ),
      ),

      const SizedBox(height: WoussonSpacing.lg),
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Expanded(
            child: WoussonCounter(
              label: 'Casses',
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
              label: 'Sales',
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
        label: 'Enregistrer la collecte',
        icon: Icons.check,
        expanded: true,
        loading: _submitting,
        // Une collecte vide est une saisie erronee, pas une journee sans
        // ponte : le bouton reste inerte tant que rien n'est compte.
        onPressed: _submitting || _total == 0 ? null : () => _submit(farmId),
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

    // Sans effectif connu, aucun taux. On n'en invente pas un : « 0 % »
    // laisserait croire a une catastrophe alors qu'on ne sait simplement
    // pas combien il y a de poules.
    if (rate == null) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(top: WoussonSpacing.xs),
      child: Text(
        'Taux de ponte : ${rate.toStringAsFixed(1)} % '
        'sur ${population!.currentCount} poules',
        style: Theme.of(
          context,
        ).textTheme.bodySmall?.copyWith(color: WoussonColors.blueLight),
      ),
    );
  }
}

/// Choix de la journee saisie.
///
/// AUJOURD'HUI PAR DEFAUT, ET C'EST LE CAS COURANT. Le selecteur ne sert
/// qu'au rattrapage -- une journee manquee pour cause de maladie, de
/// deplacement ou de telephone decharge. Sans lui, ce trou dans le taux de
/// ponte restait definitif.
///
/// PAS DE DATE FUTURE : on ne ramasse pas les oeufs de demain. La borne
/// haute est aujourd'hui, et une semaine en arriere suffit au rattrapage --
/// au-dela, c'est une reconstitution de memoire, pas un comptage.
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
          // Un fond distinct quand la date n'est pas celle du jour : c'est
          // le seul moment ou l'agent doit remarquer qu'il ne saisit pas
          // pour aujourd'hui.
          color: isToday
              ? WoussonColors.blueLightest
              : WoussonColors.redAccent.withValues(alpha: 0.08),
          borderRadius: WoussonRadius.controlBorder,
        ),
        child: Row(
          children: <Widget>[
            Icon(
              Icons.calendar_today_outlined,
              size: 18,
              color: isToday
                  ? WoussonColors.bluePrimary
                  : WoussonColors.redAccent,
            ),
            const SizedBox(width: WoussonSpacing.sm),
            Expanded(
              child: Text(
                isToday
                    ? 'Collecte d aujourd hui'
                    : 'Rattrapage du '
                          '${day.day.toString().padLeft(2, '0')}/'
                          '${day.month.toString().padLeft(2, '0')}',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: isToday ? null : WoussonColors.redAccent,
                ),
              ),
            ),
            Text(
              'Changer',
              style: theme.textTheme.bodySmall?.copyWith(
                color: WoussonColors.blueLight,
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
      firstDate: today.subtract(const Duration(days: 7)),
      lastDate: today,
    );
    if (picked != null) onPicked(productionDay(picked));
  }
}

/// Le jour est deja enregistre.
class _AlreadyRecorded extends StatelessWidget {
  const _AlreadyRecorded({required this.collection});

  final EggCollection collection;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return WoussonCard(
      title: 'Collecte du jour enregistree',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(
            '${collection.totalEggs} oeufs',
            style: theme.textTheme.headlineMedium?.copyWith(
              color: WoussonColors.bluePrimary,
            ),
          ),
          const SizedBox(height: WoussonSpacing.xs),
          Text(
            '${collection.trays} alveoles et ${collection.units} oeufs'
            '${collection.broken > 0 ? ', ${collection.broken} casses' : ''}'
            '${collection.dirty > 0 ? ', ${collection.dirty} sales' : ''}',
            style: theme.textTheme.bodySmall?.copyWith(
              color: WoussonColors.blueLight,
            ),
          ),
          const SizedBox(height: WoussonSpacing.md),
          Text(
            'Une seule collecte par jour. Corrigez celle-ci depuis '
            'Historique si le compte n est pas bon.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: WoussonColors.blueLight,
            ),
          ),
        ],
      ),
    );
  }
}

/// Les sept derniers jours, pour situer la saisie du jour.
class _RecentCollections extends ConsumerWidget {
  const _RecentCollections({required this.farmId});

  final String farmId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final recent = ref.watch(recentCollectionsProvider(farmId)).value;
    if (recent == null || recent.isEmpty) return const SizedBox.shrink();

    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          'CES DERNIERS JOURS',
          style: theme.textTheme.labelSmall?.copyWith(
            color: WoussonColors.blueLight,
            letterSpacing: 0.8,
          ),
        ),
        const SizedBox(height: WoussonSpacing.sm),
        for (final collection in recent)
          Padding(
            padding: const EdgeInsets.only(bottom: WoussonSpacing.xs),
            child: Row(
              children: <Widget>[
                SizedBox(
                  width: 72,
                  child: Text(
                    _shortDate(collection.collectionDate),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: WoussonColors.blueLight,
                    ),
                  ),
                ),
                Text(
                  '${collection.totalEggs} oeufs',
                  style: theme.textTheme.bodyMedium,
                ),
              ],
            ),
          ),
      ],
    );
  }

  static String _shortDate(DateTime date) =>
      '${date.day.toString().padLeft(2, '0')}/'
      '${date.month.toString().padLeft(2, '0')}';
}
