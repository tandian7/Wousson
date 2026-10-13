import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../app/theme/wousson_colors.dart';
import '../../../app/theme/wousson_theme.dart';
import '../../../core/errors/user_message.dart';
import '../../../core/i18n/l10n.dart';
import '../../../shared/models/measurement_unit.dart';
import '../../../shared/widgets/wousson_button.dart';
import '../../../shared/widgets/wousson_date_field.dart';
import '../../../shared/widgets/wousson_notification.dart';
import '../../../shared/widgets/wousson_text_field.dart';
import '../../../shared/widgets/wousson_unit_field.dart';
import '../../livestock/domain/livestock_category.dart';
import '../../livestock/presentation/category_choice.dart';
import '../domain/inventory.dart';
import 'inventory_providers.dart';
import 'stock_format.dart';

/// Entree ou sortie de stock, cote gestionnaire.
///
/// LE SENS EST CHOISI D'ABORD. « Entree » et « sortie » ne sont pas deux
/// valeurs d'une liste deroulante : ce sont deux gestes differents, et
/// l'exploitant sait lequel il fait avant d'ouvrir l'ecran. Les separer
/// evite le mouvement saisi a l'envers, qui fausse un stock sans qu'aucune
/// erreur n'apparaisse.
class MovementSheet extends ConsumerStatefulWidget {
  const MovementSheet({
    required this.farmId,
    required this.item,
    required this.entry,
    super.key,
  });

  final String farmId;
  final InventoryItem item;

  /// `true` pour une entree, `false` pour une sortie.
  final bool entry;

  @override
  ConsumerState<MovementSheet> createState() => _MovementSheetState();
}

class _MovementSheetState extends ConsumerState<MovementSheet> {
  final _quantityController = TextEditingController();
  final _costController = TextEditingController();
  final _notesController = TextEditingController();

  late _Reason _reason = _options.first;
  DateTime _occurredOn = DateTime.now();
  bool _submitting = false;
  String? _error;

  late final String _operationId = ref
      .read(inventoryRepositoryProvider)
      .newOperationId();

  /// Niveau courant de l'article, deja lu par la page. Nul s'il ne l'est pas.
  double? get _available => ref
      .read(stockProvider(widget.farmId))
      .value
      ?.where((line) => line.item.id == widget.item.id)
      .firstOrNull
      ?.quantity;

  /// Une sortie au-dela du stock, dite avant l'envoi. Le serveur la
  /// refuserait de toute facon (ADR-034).
  bool get _exceedsStock {
    final available = _available;
    return !widget.entry && available != null && _quantity > available;
  }

  /// L'article n'a encore aucun mouvement : il peut recevoir son stock
  /// initial, une seule fois. Stock non lu : on ne le propose pas.
  bool get _canOpen {
    final lines = ref.read(stockProvider(widget.farmId)).value;
    final line = lines?.where((l) => l.item.id == widget.item.id).firstOrNull;
    return line != null && line.level == null;
  }

  /// Les motifs proposes, selon le sens (ADR-036).
  ///
  /// L'ACHAT D'ALIMENT PASSE PAR DEPENSES : la depense fait entrer le stock.
  /// Les autres articles gardent l'achat manuel, faute d'autre chemin.
  ///
  /// `consumption` n'est pas propose ici : distribuer l'aliment passe par
  /// « + Sortie », qui choisit l'aliment et affiche son stock.
  List<_Reason> get _options => widget.entry
      ? <_Reason>[
          if (_canOpen)
            (type: InventoryMovementType.adjustmentIn, opening: true),
          (type: InventoryMovementType.adjustmentIn, opening: false),
          (type: InventoryMovementType.transferIn, opening: false),
          if (widget.item.category != InventoryCategory.feed)
            (type: InventoryMovementType.purchase, opening: false),
        ]
      : const <_Reason>[
          (type: InventoryMovementType.loss, opening: false),
          (type: InventoryMovementType.adjustmentOut, opening: false),
          (type: InventoryMovementType.transferOut, opening: false),
        ];

  /// Correction, perte, transfert : la base refuse sans justification.
  bool get _needsJustification =>
      !_reason.opening && _reason.type.needsJustification;

  bool get _missingJustification =>
      _needsJustification && _notesController.text.trim().isEmpty;

  @override
  void dispose() {
    _quantityController.dispose();
    _costController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  double? _parse(TextEditingController c) =>
      double.tryParse(c.text.trim().replaceAll(' ', '').replaceAll(',', '.'));

  double get _quantity => _parse(_quantityController) ?? 0;

  Future<void> _submit() async {
    if (_quantity <= 0) {
      setState(() => _error = context.l10n.invEnterQuantity);
      return;
    }

    final userContext = ref.read(userContextProvider).value;
    final organizationId = userContext?.organizationId;
    if (organizationId == null) {
      setState(() => _error = context.l10n.prodOrgUnknown);
      return;
    }

    setState(() {
      _submitting = true;
      _error = null;
    });

    try {
      final cost = _parse(_costController);
      final notes = _notesController.text.trim();

      await ref
          .read(inventoryRepositoryProvider)
          .recordMovement(
            organizationId: organizationId,
            farmId: widget.farmId,
            itemId: widget.item.id,
            type: _reason.type,
            isOpening: _reason.opening,
            quantity: _quantity,
            occurredOn: _occurredOn,
            // Une sortie n'a pas de prix d'entree. Vide, le cout reste
            // inconnu : jamais zero.
            unitCost: widget.entry ? cost : null,
            currency: widget.entry && cost != null
                ? ref.read(workingCurrencyProvider)
                : null,
            notes: notes.isEmpty ? null : notes,
            operationId: _operationId,
          );

      invalidateStock(ref, widget.farmId);

      if (!mounted) return;
      Navigator.of(context).pop();
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _error = describeFailure(
          error,
          action: context.l10n.lsMovementFailedAction,
        ).message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final currency = ref.watch(workingCurrencyProvider);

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
              widget.entry
                  ? context.l10n.invStockEntry
                  : context.l10n.invStockExit,
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: WoussonSpacing.xs),
            Text(
              widget.item.name,
              style: theme.textTheme.bodySmall?.copyWith(
                color: WoussonColors.textMuted,
              ),
            ),
            const SizedBox(height: WoussonSpacing.lg),

            Wrap(
              spacing: WoussonSpacing.sm,
              runSpacing: WoussonSpacing.sm,
              children: <Widget>[
                for (final reason in _options)
                  ChoiceChip(
                    label: Text(
                      reason.opening
                          ? context.l10n.invMvOpening
                          : reason.type.labelIn(context.l10n),
                    ),
                    selected: _reason == reason,
                    onSelected: _submitting
                        ? null
                        : (_) => setState(() => _reason = reason),
                  ),
              ],
            ),
            const SizedBox(height: WoussonSpacing.lg),

            WoussonTextField.number(
              // L'UNITE N'EST PAS CHOISIE ICI, et c'est deliberé. Elle est
              // celle de l'article, fixee a sa creation. Offrir une liste
              // permettrait de sortir « 5 sacs » d'un stock tenu en kilos :
              // le niveau baisserait de cinq, et l'inventaire serait faux
              // sans qu'aucun controle ne s'en apercoive.
              //
              // Elle est donc RAPPELEE, pas proposee.
              label: context.l10n.invQuantityIn(
                MeasurementUnit.labelFor(
                  widget.item.unit,
                  context.l10n,
                ).toLowerCase(),
              ),
              controller: _quantityController,
              decimal: true,
              enabled: !_submitting,
              onChanged: (_) => setState(() {}),
            ),

            if (widget.entry) ...<Widget>[
              const SizedBox(height: WoussonSpacing.md),
              WoussonTextField.number(
                label: context.l10n.invUnitCost(currency),
                helper: context.l10n.invUnitCostHelper,
                controller: _costController,
                decimal: true,
                enabled: !_submitting,
              ),
            ],

            const SizedBox(height: WoussonSpacing.md),
            WoussonTextField(
              label: _needsJustification
                  ? context.l10n.stkJustification
                  : context.l10n.lsNote,
              helper: _needsJustification
                  ? context.l10n.stkJustificationRequired
                  : context.l10n.invNoteHelper,
              controller: _notesController,
              enabled: !_submitting,
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: WoussonSpacing.md),

            WoussonDateField(
              label: context.l10n.invMovementDate,
              value: _occurredOn,
              enabled: !_submitting,
              onPicked: (d) => setState(() => _occurredOn = d),
            ),

            if (_exceedsStock) ...<Widget>[
              const SizedBox(height: WoussonSpacing.md),
              WoussonNotification.error(
                message: context.l10n.invExceedsStock(
                  formatStockAmount(_quantity),
                  formatStockAmount(_available!),
                  stockUnitLabel(widget.item.unit, context.l10n),
                ),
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
              label: context.l10n.commonSave,
              icon: Icons.check,
              expanded: true,
              loading: _submitting,
              onPressed:
                  _submitting ||
                      _quantity <= 0 ||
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

/// Un motif : son type, et s'il s'agit du stock initial.
typedef _Reason = ({InventoryMovementType type, bool opening});

/// Creation d'un article de stock.
class NewItemSheet extends ConsumerStatefulWidget {
  const NewItemSheet({required this.farmId, this.feedOnly = false, super.key});

  final String farmId;

  /// Ouverte depuis une depense d'aliment : la categorie est imposee.
  final bool feedOnly;

  @override
  ConsumerState<NewItemSheet> createState() => _NewItemSheetState();
}

class _NewItemSheetState extends ConsumerState<NewItemSheet> {
  final _nameController = TextEditingController();

  /// Unite de tenue du stock. CHOISIE, pas tapee.
  ///
  /// Le champ libre laissait entrer « Kg », « kgs », « kilo » : trois
  /// articles voisins finissaient avec trois unites qui ne s'additionnent
  /// pas, et personne ne le voyait avant de lire un inventaire.
  String _unit = MeasurementUnit.kilogram.wireName;
  final _thresholdController = TextEditingController();
  final _rationController = TextEditingController();

  InventoryCategory _category = InventoryCategory.feed;

  /// Ce que nourrit l'aliment. Obligatoire en base.
  LivestockCategory _fed = LivestockCategory.layer;
  bool _submitting = false;
  String? _error;

  @override
  void dispose() {
    _nameController.dispose();
    _thresholdController.dispose();
    _rationController.dispose();
    super.dispose();
  }

  double? _parse(TextEditingController c) =>
      double.tryParse(c.text.trim().replaceAll(' ', '').replaceAll(',', '.'));

  Future<void> _submit() async {
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      setState(() => _error = context.l10n.invNameRequired);
      return;
    }

    final userContext = ref.read(userContextProvider).value;
    final organizationId = userContext?.organizationId;
    if (organizationId == null) {
      setState(() => _error = context.l10n.prodOrgUnknown);
      return;
    }

    setState(() {
      _submitting = true;
      _error = null;
    });

    try {
      final created = await ref
          .read(inventoryRepositoryProvider)
          .createItem(
            organizationId: organizationId,
            farmId: widget.farmId,
            name: name,
            category: _category,
            unit: _unit,
            reorderThreshold: _parse(_thresholdController),
            // La ration ne vaut que pour l'aliment : c'est elle qui donne
            // l'autonomie en jours.
            dailyRationPerHen: _category == InventoryCategory.feed
                ? _parse(_rationController)
                : null,
            livestockCategory: _category == InventoryCategory.feed
                ? _fed
                : null,
          );

      invalidateStock(ref, widget.farmId);

      if (!mounted) return;
      // L'article cree revient a qui a ouvert la feuille : la depense le
      // selectionne. Sans stock : la creation n'en fait entrer aucun.
      Navigator.of(context).pop(created);
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _error = describeFailure(
          error,
          action: context.l10n.invCreateFailedAction,
        ).message;
      });
    }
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
            Text(context.l10n.invNewItem, style: theme.textTheme.titleMedium),
            const SizedBox(height: WoussonSpacing.lg),

            Wrap(
              spacing: WoussonSpacing.sm,
              runSpacing: WoussonSpacing.sm,
              children: <Widget>[
                for (final category
                    in widget.feedOnly
                        ? const <InventoryCategory>[InventoryCategory.feed]
                        : InventoryCategory.values)
                  ChoiceChip(
                    label: Text(category.labelIn(context.l10n)),
                    selected: _category == category,
                    onSelected: _submitting
                        ? null
                        : (_) => setState(() => _category = category),
                  ),
              ],
            ),
            const SizedBox(height: WoussonSpacing.lg),

            WoussonTextField(
              label: context.l10n.commonLastName,
              controller: _nameController,
              enabled: !_submitting,
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: WoussonSpacing.md),
            WoussonUnitField(
              label: context.l10n.invStockUnit,
              value: _unit,
              enabled: !_submitting,
              onChanged: (unit) => setState(() => _unit = unit),
            ),
            const SizedBox(height: WoussonSpacing.md),
            WoussonTextField.number(
              label: context.l10n.invAlertThreshold,
              helper: context.l10n.invThresholdHelper,
              controller: _thresholdController,
              decimal: true,
              enabled: !_submitting,
            ),

            if (_category == InventoryCategory.feed) ...<Widget>[
              const SizedBox(height: WoussonSpacing.md),
              CategoryChoice(
                label: context.l10n.invFeeds,
                value: _fed,
                enabled: !_submitting,
                onChanged: (value) =>
                    setState(() => _fed = value ?? LivestockCategory.layer),
              ),
              const SizedBox(height: WoussonSpacing.md),
              WoussonTextField.number(
                label: context.l10n.invRationPerDay(_fed.oneIn(context.l10n)),
                helper: context.l10n.invRationHelper,
                controller: _rationController,
                decimal: true,
                enabled: !_submitting,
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
            WoussonButton.primary(
              label: context.l10n.invCreate,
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

/// Ouvre la saisie d'un mouvement.
///
/// Le sens est choisi AVANT d'ouvrir la feuille : voir [MovementSheet].
void showMovementSheet(
  BuildContext context, {
  required String farmId,
  required InventoryItem item,
  required bool entry,
}) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (_) => MovementSheet(farmId: farmId, item: item, entry: entry),
  );
}

/// Ouvre la creation d'un article. Rend l'article cree, ou rien.
Future<InventoryItem?> showNewItemSheet(
  BuildContext context, {
  required String farmId,
  bool feedOnly = false,
}) {
  return showModalBottomSheet<InventoryItem>(
    context: context,
    isScrollControlled: true,
    builder: (_) => NewItemSheet(farmId: farmId, feedOnly: feedOnly),
  );
}
