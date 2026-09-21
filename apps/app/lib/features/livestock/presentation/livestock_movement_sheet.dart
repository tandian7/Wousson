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
import '../../../shared/widgets/wousson_text_field.dart';
import '../../farms/domain/farm.dart';
import '../../farms/presentation/current_farm_guard.dart';
import '../domain/livestock_category.dart';
import '../domain/livestock_event.dart';
import 'category_choice.dart';
import 'livestock_providers.dart';

/// Enregistrement d'un mouvement de cheptel.
///
/// UN EVENEMENT, JAMAIS UNE CORRECTION D'EFFECTIF (ADR-003). On n'ecrit
/// pas « il y a maintenant 9 400 poules » : on ecrit « 600 poules sont
/// arrivees le 12 mars ». L'effectif se recalcule depuis ces evenements,
/// et c'est ce qui permet de repondre a « pourquoi » et pas seulement a
/// « combien ».
///
/// LE SENS EST CHOISI AVANT D'OUVRIR, pas dans une liste. « Arrivage » et
/// « transfert sortant » ne sont pas deux valeurs d'un menu : ce sont deux
/// gestes differents, et l'exploitant sait lequel il fait. Les melanger
/// produit le mouvement saisi a l'envers, qui fausse deux fermes a la fois
/// sans qu'aucune erreur n'apparaisse.
///
/// LA SORTIE EST PLAFONNEE PAR L'EFFECTIF. On ne transfere pas plus de
/// poules qu'il n'y en a : le serveur laisserait passer, et l'effectif
/// deviendrait negatif -- ce qui n'a aucun sens et fausse le taux de ponte
/// de toute la ferme.
class LivestockMovementSheet extends ConsumerStatefulWidget {
  const LivestockMovementSheet({
    required this.farmId,
    required this.type,
    super.key,
  });

  final String farmId;

  /// Le sens du mouvement, decide par l'ecran appelant.
  final LivestockEventType type;

  @override
  ConsumerState<LivestockMovementSheet> createState() =>
      _LivestockMovementSheetState();
}

class _LivestockMovementSheetState
    extends ConsumerState<LivestockMovementSheet> {
  final _notesController = TextEditingController();

  int _quantity = 0;
  DateTime _occurredOn = DateTime.now();

  /// Une bete garde sa categorie : une reforme de pondeuses ne touche pas
  /// aux poussins, un transfert de poussins les fait arriver poussins.
  LivestockCategory _category = LivestockCategory.layer;
  bool _submitting = false;
  String? _error;

  /// La ferme qui recoit. Ne concerne que le transfert.
  ///
  /// LA DESTINATION EST UN CHAMP, PAS UNE NOTE. Elle etait demandee dans
  /// « Ferme de destination, transporteur, motif » -- du texte libre, que
  /// rien ne reliait a une ferme reelle. Les poules partaient de nulle
  /// part vers nulle part, et l'effectif de l'organisation baissait sans
  /// explication.
  String? _destinationId;

  @override
  void dispose() {
    _notesController.dispose();
    super.dispose();
  }

  /// UN TRANSFERT N'EST PLUS UN EVENEMENT ORDINAIRE. Il en produit deux,
  /// dans deux fermes, et passe par `record_farm_transfer`.
  bool get _isTransfer => widget.type == LivestockEventType.transferOut;

  bool get _isEntry =>
      widget.type == LivestockEventType.arrival ||
      widget.type == LivestockEventType.transferIn;

  String get _title => switch (widget.type) {
    LivestockEventType.arrival => 'Nouvel arrivage',
    LivestockEventType.transferIn => 'Transfert entrant',
    LivestockEventType.transferOut => 'Transfert vers une autre ferme',
    LivestockEventType.culling => 'Réforme',
    LivestockEventType.mortality => 'Mortalité',
    LivestockEventType.layingStartOut ||
    LivestockEventType.layingStartIn => 'Mise en ponte',
  };

  String get _hint => switch (widget.type) {
    LivestockEventType.arrival =>
      'Renfort de poules ajoute au cheptel existant.',
    LivestockEventType.transferIn => 'Poules reçues d’une autre ferme.',
    LivestockEventType.transferOut =>
      'Les deux fermes sont mises à jour ensemble.',
    LivestockEventType.culling => 'Sortie de fin de cycle.',
    LivestockEventType.mortality => 'Poules mortes.',
    LivestockEventType.layingStartOut ||
    LivestockEventType.layingStartIn => 'Des poussins passent en pondeuses.',
  };

  Future<void> _submit() async {
    final organizationId = ref.read(userContextProvider).value?.organizationId;
    if (organizationId == null) {
      setState(() => _error = 'Votre organisation n’a pas pu être déterminée.');
      return;
    }

    setState(() {
      _submitting = true;
      _error = null;
    });

    try {
      final notes = _notesController.text.trim();

      final repository = ref.read(livestockRepositoryProvider);
      final destination = _destinationId;

      if (_isTransfer) {
        await repository.recordTransfer(
          fromFarmId: widget.farmId,
          toFarmId: destination!,
          category: _category,
          quantity: _quantity,
          occurredOn: _occurredOn,
          notes: notes.isEmpty ? null : notes,
        );
      } else {
        await repository.recordEvent(
          organizationId: organizationId,
          farmId: widget.farmId,
          category: _category,
          type: widget.type,
          quantity: _quantity,
          occurredOn: _occurredOn,
          notes: notes.isEmpty ? null : notes,
        );
      }

      ref
        ..invalidate(farmPopulationProvider(widget.farmId))
        ..invalidate(livestockEventsProvider(widget.farmId));

      // LA FERME QUI RECOIT A CHANGE ELLE AUSSI. Sans cela son effectif
      // resterait celui d'avant jusqu'au prochain demarrage, et deux
      // ecrans donneraient deux nombres pour la meme ferme.
      if (destination != null) {
        ref
          ..invalidate(farmPopulationProvider(destination))
          ..invalidate(livestockEventsProvider(destination));
      }

      if (!mounted) return;
      Navigator.of(
        context,
      ).pop('${_category.count(_quantity)} : $_title enregistré.');
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _error = describeFailure(
          error,
          action: 'Le mouvement n’a pas pu être enregistré.',
        ).message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final population = ref.watch(farmPopulationProvider(widget.farmId)).value;

    // Une sortie ne peut pas depasser l'effectif present. Une entree, si :
    // rien ne borne un arrivage.
    final ceiling = _isEntry
        ? 99999
        : (population?.countOf(_category) ?? 99999);

    // L'ARRIVAGE MONTRE TOUJOURS LE CHOIX : c'est par lui que les poussins
    // entrent. Les sorties ne le montrent que si la ferme en compte.
    final showCategory =
        widget.type == LivestockEventType.arrival ||
        (population?.hasChicks ?? false);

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
            Text(_title, style: theme.textTheme.titleMedium),
            const SizedBox(height: WoussonSpacing.xs),
            Text(
              _hint,
              style: theme.textTheme.bodySmall?.copyWith(
                color: WoussonColors.blueLight,
              ),
            ),
            const SizedBox(height: WoussonSpacing.lg),

            if (showCategory) ...<Widget>[
              CategoryChoice(
                value: _category,
                enabled: !_submitting,
                onChanged: (value) => setState(() {
                  _category = value ?? LivestockCategory.layer;
                  _quantity = 0;
                }),
              ),
              const SizedBox(height: WoussonSpacing.lg),
            ],

            if (_isTransfer) ...<Widget>[
              _DestinationField(
                currentFarmId: widget.farmId,
                value: _destinationId,
                enabled: !_submitting,
                onChanged: (id) => setState(() => _destinationId = id),
              ),
              const SizedBox(height: WoussonSpacing.lg),
            ],

            WoussonCounter(
              label: 'Nombre de ${_category.many}',
              value: _quantity,
              // Le pas de dix : un arrivage se compte en centaines, et
              // atteindre 600 par pas de 1 demanderait six cents appuis.
              step: 10,
              maximum: ceiling,
              enabled: !_submitting,
              onChanged: (value) => setState(() => _quantity = value),
            ),

            if (!_isEntry && population != null) ...<Widget>[
              const SizedBox(height: WoussonSpacing.xs),
              Text(
                'Effectif présent : '
                '${_category.count(population.countOf(_category))}.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: WoussonColors.blueLight,
                ),
              ),
            ],

            const SizedBox(height: WoussonSpacing.lg),
            _DateField(
              value: _occurredOn,
              enabled: !_submitting,
              onPicked: (day) => setState(() => _occurredOn = day),
            ),

            const SizedBox(height: WoussonSpacing.md),
            WoussonTextField(
              label: 'Note',
              helper: _isTransfer
                  ? 'Transporteur, motif.'
                  : 'Provenance, race, motif.',
              controller: _notesController,
              enabled: !_submitting,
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
              // Un mouvement de zero poule n'est pas un mouvement.
              // On n'enregistre pas un transfert sans savoir vers ou.
              onPressed:
                  _submitting ||
                      _quantity == 0 ||
                      (_isTransfer && _destinationId == null)
                  ? null
                  : _submit,
            ),
          ],
        ),
      ),
    );
  }
}

/// La ferme qui recoit.
///
/// LA FERME COURANTE EN EST EXCLUE : une ferme ne se transfere pas a
/// elle-meme, et le serveur le refuse. La proposer n'aurait servi qu'a
/// faire echouer la saisie une fois tout rempli.
///
/// UNE SEULE FERME DANS L'ORGANISATION, PAS DE TRANSFERT. Le champ le dit
/// plutot que d'afficher une liste vide qu'on prendrait pour une panne.
class _DestinationField extends ConsumerWidget {
  const _DestinationField({
    required this.currentFarmId,
    required this.value,
    required this.enabled,
    required this.onChanged,
  });

  final String currentFarmId;
  final String? value;
  final bool enabled;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final farms = ref.watch(accessibleFarmsProvider).value ?? const <Farm>[];
    final others = farms
        .where((farm) => farm.id != currentFarmId)
        .toList(growable: false);

    if (others.isEmpty) {
      return Text(
        'Aucune autre ferme dans votre organisation.',
        style: theme.textTheme.bodySmall?.copyWith(
          color: WoussonColors.blueLight,
        ),
      );
    }

    return DropdownButtonFormField<String>(
      initialValue: value,
      isExpanded: true,
      decoration: const InputDecoration(
        labelText: 'Ferme de destination',
        border: OutlineInputBorder(),
      ),
      hint: const Text('Choisir la ferme'),
      items: <DropdownMenuItem<String>>[
        for (final farm in others)
          DropdownMenuItem<String>(
            value: farm.id,
            child: Text(farm.name, overflow: TextOverflow.ellipsis),
          ),
      ],
      onChanged: enabled ? onChanged : null,
    );
  }
}

/// Date de l'evenement.
///
/// PAS DE DATE FUTURE : on n'enregistre pas des poules qui arriveront. La
/// borne haute est aujourd'hui.
class _DateField extends StatelessWidget {
  const _DateField({
    required this.value,
    required this.enabled,
    required this.onPicked,
  });

  final DateTime value;
  final bool enabled;
  final ValueChanged<DateTime> onPicked;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return InkWell(
      onTap: enabled ? () => _pick(context) : null,
      borderRadius: WoussonRadius.controlBorder,
      child: Container(
        padding: const EdgeInsets.all(WoussonSpacing.md),
        decoration: BoxDecoration(
          color: WoussonColors.blueLightest,
          borderRadius: WoussonRadius.controlBorder,
        ),
        child: Row(
          children: <Widget>[
            const Icon(
              Icons.calendar_today_outlined,
              size: 18,
              color: WoussonColors.bluePrimary,
            ),
            const SizedBox(width: WoussonSpacing.sm),
            Expanded(
              child: Text(
                '${value.day.toString().padLeft(2, '0')}/'
                '${value.month.toString().padLeft(2, '0')}/${value.year}',
                style: theme.textTheme.bodyMedium,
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
      initialDate: value,
      firstDate: woussonCalendarFloor,
      lastDate: today,
    );
    if (picked != null) onPicked(productionDay(picked));
  }
}

/// Ecran commun aux arrivages et aux transferts.
///
/// UN SEUL ECRAN, DEUX SENS. Arrivages et Mouvements posent la meme
/// question -- qu'est-ce qui est entre ou sorti, et quand -- et se lisent
/// de la meme facon. Les ecrire deux fois donnerait deux endroits ou
/// corriger la meme chose.
class LivestockEventList extends ConsumerStatefulWidget {
  const LivestockEventList({
    required this.farmId,
    required this.types,
    required this.emptyMessage,
    required this.actions,
    super.key,
  });

  final String farmId;

  /// Les types d'evenements que cet ecran montre.
  final Set<LivestockEventType> types;

  final String emptyMessage;

  /// Les gestes proposes, dans l'ordre des boutons.
  final List<LivestockEventType> actions;

  @override
  ConsumerState<LivestockEventList> createState() => _LivestockEventListState();
}

class _LivestockEventListState extends ConsumerState<LivestockEventList> {
  String? _confirmation;

  Future<void> _open(LivestockEventType type) async {
    final message = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (_) => LivestockMovementSheet(farmId: widget.farmId, type: type),
    );

    if (!mounted || message == null) return;
    setState(() => _confirmation = message);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final events = ref.watch(livestockEventsProvider(widget.farmId));
    final population = ref.watch(farmPopulationProvider(widget.farmId)).value;

    return Scaffold(
      body: RefreshIndicator(
        onRefresh: () async {
          ref
            ..invalidate(livestockEventsProvider(widget.farmId))
            ..invalidate(farmPopulationProvider(widget.farmId));
          await ref.read(livestockEventsProvider(widget.farmId).future);
        },
        child: ListView(
          padding: const EdgeInsets.all(WoussonSpacing.lg),
          children: <Widget>[
            if (_confirmation != null) ...<Widget>[
              WoussonNotification.success(
                title: 'Enregistre',
                message: _confirmation!,
                onDismiss: () => setState(() => _confirmation = null),
              ),
              const SizedBox(height: WoussonSpacing.lg),
            ],

            if (population != null)
              Text(
                population.hasChicks
                    ? 'Effectif présent : '
                          '${LivestockCategory.layer.count(population.layers)}, '
                          '${LivestockCategory.chick.count(population.chicks)}.'
                    : 'Effectif présent : '
                          '${LivestockCategory.layer.count(population.layers)}.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: WoussonColors.blueLight,
                ),
              ),
            const SizedBox(height: WoussonSpacing.md),

            events.when(
              loading: () => const Padding(
                padding: EdgeInsets.symmetric(vertical: WoussonSpacing.xl),
                child: Center(child: CircularProgressIndicator()),
              ),
              error: (error, _) => Text(
                'Les mouvements n’ont pas pu être lus. Vous pouvez tout de '
                'même en enregistrer un.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: WoussonColors.blueLight,
                ),
              ),
              data: (list) {
                final shown = list
                    .where((event) => widget.types.contains(event.type))
                    .toList(growable: false);

                if (shown.isEmpty) {
                  return Text(
                    widget.emptyMessage,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: WoussonColors.blueLight,
                    ),
                  );
                }

                return Column(
                  children: <Widget>[
                    for (final event in shown)
                      _EventRow(
                        event: event,
                        // Les deux categories dans la ferme : chaque ligne
                        // dit la sienne.
                        withCategory:
                            (population?.hasLayerHistory ?? false) &&
                            (population?.hasChickHistory ?? false),
                      ),
                  ],
                );
              },
            ),

            // Le bouton flottant recouvre la fin de la liste.
            const SizedBox(height: WoussonSpacing.xxl * 2),
          ],
        ),
      ),
      floatingActionButton: widget.actions.length == 1
          ? FloatingActionButton.extended(
              onPressed: () => _open(widget.actions.first),
              icon: const Icon(Icons.add),
              label: Text(_actionLabel(widget.actions.first)),
            )
          : Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: <Widget>[
                for (final type in widget.actions) ...<Widget>[
                  FloatingActionButton.extended(
                    heroTag: type.wireName,
                    onPressed: () => _open(type),
                    icon: Icon(
                      type == LivestockEventType.transferIn
                          ? Icons.south_west
                          : Icons.north_east,
                    ),
                    label: Text(_actionLabel(type)),
                  ),
                  const SizedBox(height: WoussonSpacing.sm),
                ],
              ],
            ),
    );
  }

  static String _actionLabel(LivestockEventType type) => switch (type) {
    LivestockEventType.arrival => 'Arrivage',
    LivestockEventType.transferIn => 'Entrant',
    LivestockEventType.transferOut => 'Sortant',
    LivestockEventType.culling => 'Réforme',
    LivestockEventType.mortality => 'Mortalité',
    LivestockEventType.layingStartOut ||
    LivestockEventType.layingStartIn => 'Mise en ponte',
  };
}

class _EventRow extends StatelessWidget {
  const _EventRow({required this.event, required this.withCategory});

  final LivestockEvent event;
  final bool withCategory;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final entering =
        event.type == LivestockEventType.arrival ||
        event.type == LivestockEventType.transferIn ||
        event.type == LivestockEventType.layingStartIn;

    return Padding(
      padding: const EdgeInsets.only(bottom: WoussonSpacing.sm),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          SizedBox(
            width: 72,
            child: Text(
              '${event.occurredOn.day.toString().padLeft(2, '0')}/'
              '${event.occurredOn.month.toString().padLeft(2, '0')}',
              style: theme.textTheme.bodySmall?.copyWith(
                color: WoussonColors.blueLight,
              ),
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  withCategory
                      ? '${_describe(event)} · ${event.category.label}'
                      : _describe(event),
                  style: theme.textTheme.bodyMedium,
                ),
                if (event.notes != null && event.notes!.isNotEmpty)
                  Text(
                    event.notes!,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: WoussonColors.blueLight,
                    ),
                  ),
              ],
            ),
          ),
          Text(
            '${entering ? '+' : '−'}${event.quantity}',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: entering
                  ? WoussonColors.bluePrimary
                  : WoussonColors.redAccent,
            ),
          ),
        ],
      ),
    );
  }

  static String _describe(LivestockEvent event) => switch (event.type) {
    LivestockEventType.arrival =>
      event.isInitial ? 'Mise en place' : 'Arrivage',
    LivestockEventType.mortality => 'Mortalité',
    LivestockEventType.culling => 'Réforme',
    LivestockEventType.transferIn => 'Transfert entrant',
    LivestockEventType.transferOut => 'Transfert sortant',
    LivestockEventType.layingStartOut ||
    LivestockEventType.layingStartIn => 'Mise en ponte',
  };
}

/// Arrivages : les poules qui entrent dans la ferme.
///
/// LA MISE EN PLACE INITIALE EST UN ARRIVAGE (ADR-003). Elle n'est pas un
/// objet a part : c'est le premier evenement de la serie, et c'est ce qui
/// permet a l'effectif de se recalculer sans qu'aucun compteur ne soit
/// stocke.
class ArrivalsScreen extends StatelessWidget {
  const ArrivalsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return _WithFarm(
      builder: (farmId) => LivestockEventList(
        farmId: farmId,
        types: const <LivestockEventType>{LivestockEventType.arrival},
        emptyMessage:
            'Aucun arrivage enregistre. Le premier porte l’effectif de '
            'départ de la ferme.',
        actions: const <LivestockEventType>[LivestockEventType.arrival],
      ),
    );
  }
}

/// Mouvements : les transferts entre fermes.
///
/// UN SEUL BOUTON, ET IL PART D'ICI. La liste montre les deux sens --
/// depart et arrivee -- mais on n'enregistre qu'un envoi, depuis la ferme
/// qu'on regarde vers une autre. Le serveur ecrit les deux cotes ensemble.
///
/// L'ARRIVEE NE SE SAISIT PLUS A LA MAIN, et c'est ce qui change tout.
/// Deux boutons independants laissaient un envoi jamais recu invisible :
/// l'effectif de l'organisation baissait sans que personne puisse dire ou
/// etaient passees les poules. Les deux cotes naissent maintenant du meme
/// geste, sous le meme `transfer_group_id`, ou aucun des deux ne nait.
class MovementsScreen extends StatelessWidget {
  const MovementsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return _WithFarm(
      builder: (farmId) => LivestockEventList(
        farmId: farmId,
        types: const <LivestockEventType>{
          LivestockEventType.transferIn,
          LivestockEventType.transferOut,
        },
        emptyMessage: 'Aucun transfert entre fermes enregistre.',
        actions: const <LivestockEventType>[LivestockEventType.transferOut],
      ),
    );
  }
}

/// Petit adaptateur : ces deux ecrans ont besoin de la ferme courante.
class _WithFarm extends StatelessWidget {
  const _WithFarm({required this.builder});

  final Widget Function(String farmId) builder;

  @override
  Widget build(BuildContext context) =>
      CurrentFarmGuard(builder: (context, farmId) => builder(farmId));
}
