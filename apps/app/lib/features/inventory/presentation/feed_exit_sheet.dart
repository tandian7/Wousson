import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../app/theme/wousson_colors.dart';
import '../../../app/theme/wousson_theme.dart';
import '../../../core/errors/user_message.dart';
import '../../../core/i18n/french_elision.dart';
import '../../../core/i18n/l10n.dart';
import '../../../shared/utils/french_number.dart';
import '../../../shared/widgets/wousson_button.dart';
import '../../../shared/widgets/wousson_counter.dart';
import '../../../shared/widgets/wousson_date_field.dart';
import '../../../shared/widgets/wousson_notification.dart';
import '../../../shared/widgets/wousson_text_field.dart';
import '../../livestock/domain/livestock_category.dart';
import '../../livestock/domain/livestock_event.dart' show productionDay;
import '../../livestock/presentation/livestock_providers.dart';
import '../domain/inventory.dart';
import 'inventory_providers.dart';
import 'stock_format.dart';

/// Nouvelle sortie d'aliment.
///
/// C'EST UNE SORTIE, JAMAIS UNE ENTREE. L'achat et la reception passent
/// par `MovementSheet`. Le motif, lui, se choisit : consommation par
/// defaut, perte, ajustement ou transfert (ADR-034).
///
/// LE TYPE D'ALIMENT EST OBLIGATOIRE, meme s'il n'y en a qu'un. Preselec-
/// tionner le premier article ferait sortir du mauvais le jour ou la ferme
/// en tient deux, ponte et demarrage, sans que rien ne le signale, et
/// deux stocks seraient faux en meme temps.
///
/// LE STOCK SUIT LE CHOIX. Il s'affiche des qu'un aliment est selectionne,
/// avant la saisie de la quantite : il faut savoir ce qu'il reste avant de
/// decider ce qu'on sort, pas apres.
///
/// AU-DELA DU STOCK, LA FEUILLE LE DIT. Le compteur ne plafonne plus en
/// silence : une quantite ramenee au stock sans prevenir enregistrait autre
/// chose que ce qu'on avait tape. PostgreSQL refuse de toute facon.
///
/// UN COMPTEUR, PAS UN CLAVIER. Dans le poulailler on saisit debout,
/// parfois avec des gants.
///
/// EXIGE LE RESEAU (ADR-008). Le bouton attend la reponse de PostgreSQL.
/// Ce qu'il confirme est acquis, jamais « en attente d'envoi ».
class FeedExitSheet extends ConsumerStatefulWidget {
  const FeedExitSheet({
    required this.farmId,
    required this.lines,
    this.initialItemId,
    super.key,
  });

  final String farmId;

  /// L'aliment deja choisi, quand la sortie part de sa fiche : le choisir
  /// une seconde fois n'apprendrait rien.
  final String? initialItemId;

  /// Articles d'aliment de la ferme, avec leur niveau courant.
  final List<StockLine> lines;

  @override
  ConsumerState<FeedExitSheet> createState() => _FeedExitSheetState();
}

class _FeedExitSheetState extends ConsumerState<FeedExitSheet> {
  final _notesController = TextEditingController();

  late String? _itemId = widget.initialItemId;
  int _quantity = 0;
  InventoryMovementType _type = InventoryMovementType.consumption;

  /// A qui l'aliment est donne. Preremplie avec ce que l'article nourrit ;
  /// une analyse, pas un second stock (ADR-036).
  late StockDestination? _destination = StockDestination.fromCategory(
    _selected?.item.livestockCategory,
  );

  /// Le jour de la distribution, pas celui de la saisie.
  ///
  /// LA CONSOMMATION SE COMPTE PAR JOUR. Reporter au jour de la saisie
  /// l'aliment distribue mardi fausse deux journees : celle de mardi, qui
  /// parait n'avoir rien consomme, et celle du report, qui parait en avoir
  /// consomme le double.
  DateTime _occurredOn = productionDay(DateTime.now());

  /// Le meme d'un essai a l'autre : une reponse perdue suivie d'un second
  /// appui retrouve la sortie deja ecrite au lieu d'en creer une autre.
  late final String _operationId = ref
      .read(inventoryRepositoryProvider)
      .newOperationId();

  bool _submitting = false;
  String? _error;

  @override
  void dispose() {
    _notesController.dispose();
    super.dispose();
  }

  StockLine? get _selected =>
      widget.lines.where((line) => line.item.id == _itemId).firstOrNull;

  /// Stock inconnu : on ne bloque pas. Une lecture echouee ne doit pas
  /// empecher de travailler ; le serveur tranchera.
  bool get _exceedsStock {
    final available = _selected?.quantity;
    return available != null && _quantity > available;
  }

  bool get _missingJustification =>
      _type.needsJustification && _notesController.text.trim().isEmpty;

  Future<void> _submit() async {
    final line = _selected;
    if (line == null) return;

    final organizationId = ref.read(userContextProvider).value?.organizationId;
    if (organizationId == null) {
      setState(() => _error = context.l10n.prodOrgUnknown);
      return;
    }

    setState(() {
      _submitting = true;
      _error = null;
    });

    final notes = _notesController.text.trim();

    try {
      await ref
          .read(inventoryRepositoryProvider)
          .recordMovement(
            organizationId: organizationId,
            farmId: widget.farmId,
            itemId: line.item.id,
            type: _type,
            quantity: _quantity.toDouble(),
            occurredOn: _occurredOn,
            destination: _type == InventoryMovementType.consumption
                ? _destination
                : null,
            notes: notes.isEmpty ? null : notes,
            operationId: _operationId,
          );

      // Le stock ET l'historique sont relus : la page montre le nouveau
      // niveau et la nouvelle ligne sans qu'il faille tirer vers le bas.
      invalidateStock(ref, widget.farmId);

      if (!mounted) return;
      Navigator.of(context).pop(
        context.l10n.feedExitSaved(
          '$_quantity',
          stockUnitLabel(line.item.unit, context.l10n),
          line.item.name,
          elisionBefore(line.item.name),
        ),
      );
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _error = describeFailure(
          error,
          action: context.l10n.feedExitFailedAction,
        ).message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final selected = _selected;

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
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(context.l10n.feedNewExit, style: theme.textTheme.titleMedium),
            const SizedBox(height: WoussonSpacing.lg),

            DropdownButtonFormField<String>(
              initialValue: _itemId,
              isExpanded: true,
              decoration: InputDecoration(
                labelText: context.l10n.feedType,
                border: const OutlineInputBorder(),
              ),
              hint: Text(context.l10n.feedChoose),
              items: <DropdownMenuItem<String>>[
                for (final line in widget.lines)
                  DropdownMenuItem<String>(
                    value: line.item.id,
                    child: Text(switch (line.item.livestockCategory) {
                      final fed? =>
                        '${line.item.name}, ${fed.manyIn(context.l10n)}',
                      null => line.item.name,
                    }, overflow: TextOverflow.ellipsis),
                  ),
              ],
              onChanged: _submitting
                  ? null
                  : (value) => setState(() {
                      _itemId = value;
                      _destination = StockDestination.fromCategory(
                        _selected?.item.livestockCategory,
                      );
                      // La quantite repart de zero : un nombre saisi pour
                      // un aliment n'a aucun sens pour un autre.
                      _quantity = 0;
                    }),
            ),
            const SizedBox(height: WoussonSpacing.lg),

            _AvailableStock(line: selected),
            const SizedBox(height: WoussonSpacing.lg),

            Text(
              context.l10n.invReason,
              style: theme.textTheme.labelSmall?.copyWith(
                color: WoussonColors.textMuted,
              ),
            ),
            const SizedBox(height: WoussonSpacing.sm),
            Wrap(
              spacing: WoussonSpacing.sm,
              runSpacing: WoussonSpacing.sm,
              children: <Widget>[
                for (final type in exitTypes)
                  ChoiceChip(
                    label: Text(type.labelIn(context.l10n)),
                    selected: _type == type,
                    onSelected: _submitting
                        ? null
                        : (_) => setState(() => _type = type),
                  ),
              ],
            ),
            if (_type == InventoryMovementType.consumption &&
                selected != null) ...<Widget>[
              const SizedBox(height: WoussonSpacing.lg),
              Text(
                context.l10n.stkDestination,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: WoussonColors.textMuted,
                ),
              ),
              const SizedBox(height: WoussonSpacing.sm),
              Wrap(
                spacing: WoussonSpacing.sm,
                runSpacing: WoussonSpacing.sm,
                children: <Widget>[
                  for (final destination in StockDestination.values)
                    ChoiceChip(
                      label: Text(destination.labelIn(context.l10n)),
                      selected: _destination == destination,
                      onSelected: _submitting
                          ? null
                          : (_) => setState(() => _destination = destination),
                    ),
                ],
              ),
            ],
            const SizedBox(height: WoussonSpacing.lg),

            WoussonDateField(
              label: context.l10n.feedExitDay,
              value: _occurredOn,
              enabled: !_submitting,
              onPicked: (day) => setState(() => _occurredOn = day),
            ),
            const SizedBox(height: WoussonSpacing.lg),

            WoussonCounter(
              label: selected == null
                  ? context.l10n.feedQuantityOut
                  : context.l10n.feedQuantityOutUnit(
                      stockUnitLabel(selected.item.unit, context.l10n),
                    ),
              value: _quantity,
              // Le pas de 1 conviendrait a des sacs, pas a des kilos. Dix
              // est le compromis : un sac pese 25 ou 50 kg, et atteindre 50
              // par pas de 1 demanderait cinquante appuis.
              step: 10,
              maximum: 999999,
              enabled: !_submitting && selected != null,
              onChanged: (value) => setState(() => _quantity = value),
            ),
            if (_type == InventoryMovementType.consumption)
              _RationSuggestion(
                farmId: widget.farmId,
                line: selected,
                enabled: !_submitting,
                onPick: (value) => setState(() => _quantity = value),
              ),

            if (_exceedsStock) ...<Widget>[
              const SizedBox(height: WoussonSpacing.md),
              WoussonNotification.error(
                message: context.l10n.invExceedsStock(
                  formatStockAmount(_quantity.toDouble()),
                  formatStockAmount(selected!.quantity!),
                  stockUnitLabel(selected.item.unit, context.l10n),
                ),
              ),
            ],
            const SizedBox(height: WoussonSpacing.md),

            WoussonTextField(
              label: _type.needsJustification
                  ? context.l10n.stkJustification
                  : context.l10n.lsNote,
              helper: _type.needsJustification
                  ? context.l10n.stkJustificationRequired
                  : context.l10n.invNoteHelper,
              controller: _notesController,
              enabled: !_submitting,
              onChanged: (_) => setState(() {}),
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
              icon: Icons.check,
              expanded: true,
              loading: _submitting,
              onPressed:
                  _submitting ||
                      selected == null ||
                      _quantity == 0 ||
                      _exceedsStock ||
                      _missingJustification
                  ? null
                  : _submit,
            ),
          ],
        ),
      ),
    );
  }
}

/// Stock de l'aliment choisi, affiche avant la saisie.
class _AvailableStock extends StatelessWidget {
  const _AvailableStock({required this.line});

  final StockLine? line;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final current = line;

    if (current == null) {
      return Text(
        context.l10n.feedChooseToSeeStock,
        style: theme.textTheme.bodySmall?.copyWith(
          color: WoussonColors.textMuted,
        ),
      );
    }

    final quantity = current.quantity;
    final low = current.isBelowThreshold ?? false;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(
          context.l10n.feedAvailableStock,
          style: theme.textTheme.labelSmall?.copyWith(
            color: WoussonColors.textMuted,
          ),
        ),
        const SizedBox(height: WoussonSpacing.xs),
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: <Widget>[
            Text(
              // Un stock pas encore lu n'est pas un stock vide. « 0 »
              // ferait croire a une rupture.
              quantity == null
                  ? context.l10n.invNoEntryYet
                  : formatInteger(quantity),
              style: theme.textTheme.headlineMedium?.copyWith(
                color: low
                    ? WoussonColors.redAccent
                    : WoussonColors.bluePrimary,
              ),
            ),
            const SizedBox(width: WoussonSpacing.sm),
            Padding(
              padding: const EdgeInsets.only(bottom: WoussonSpacing.xs),
              child: Text(
                stockUnitLabel(current.item.unit, context.l10n),
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: WoussonColors.textMuted,
                ),
              ),
            ),
          ],
        ),
        if (low) ...<Widget>[
          const SizedBox(height: WoussonSpacing.xs),
          Text(
            context.l10n.feedBelowThreshold,
            style: theme.textTheme.bodySmall?.copyWith(
              color: WoussonColors.redAccent,
            ),
          ),
        ],
      ],
    );
  }
}

/// Ouvre la saisie d'une sortie. Rend le message de confirmation, ou rien
/// si la feuille a ete fermee sans enregistrer.
Future<String?> showFeedExitSheet(
  BuildContext context, {
  required String farmId,
  required List<StockLine> lines,
  String? initialItemId,
}) {
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    builder: (_) => FeedExitSheet(
      farmId: farmId,
      lines: lines,
      initialItemId: initialItemId,
    ),
  );
}

/// La ration du jour, proposee d'un appui.
///
/// L'ARTICLE DECLARE SA RATION ET LA BETE QU'IL NOURRIT : ration x effectif
/// de cette categorie donne ce qu'on distribue un jour ordinaire. Une
/// proposition, jamais une saisie : rien ne part sans le bouton.
class _RationSuggestion extends ConsumerWidget {
  const _RationSuggestion({
    required this.farmId,
    required this.line,
    required this.enabled,
    required this.onPick,
  });

  final String farmId;
  final StockLine? line;
  final bool enabled;
  final ValueChanged<int> onPick;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final item = line?.item;
    final ration = item?.dailyRationPerHen;
    final population = ref.watch(farmPopulationProvider(farmId)).value;
    if (item == null || ration == null || ration <= 0 || population == null) {
      return const SizedBox.shrink();
    }

    final category = item.livestockCategory ?? LivestockCategory.layer;
    final birds = population.countOf(category);
    final daily = (ration * birds).round();
    if (daily <= 0) return const SizedBox.shrink();

    return Align(
      alignment: Alignment.centerLeft,
      child: TextButton.icon(
        icon: const Icon(Icons.auto_fix_high_outlined, size: 18),
        label: Text(
          context.l10n.feedRationSuggestion(
            formatInteger(daily),
            stockUnitLabel(item.unit, context.l10n),
            category.countIn(birds, context.l10n),
          ),
        ),
        onPressed: enabled ? () => onPick(daily) : null,
      ),
    );
  }
}
