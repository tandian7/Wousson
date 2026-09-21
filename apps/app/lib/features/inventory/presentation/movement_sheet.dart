import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../app/theme/wousson_colors.dart';
import '../../../app/theme/wousson_theme.dart';
import '../../../core/errors/user_message.dart';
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

  late InventoryMovementType _type = widget.entry
      ? InventoryMovementType.purchase
      : InventoryMovementType.loss;
  DateTime _occurredOn = DateTime.now();
  bool _submitting = false;
  String? _error;

  /// Les types proposes, selon le sens.
  ///
  /// `consumption` n'est PAS propose au gestionnaire : sortir l'aliment pour
  /// les poules est un geste de terrain, et PostgreSQL le lui refuserait.
  /// Afficher un choix que la base rejette produirait un bouton qui mene a
  /// une erreur.
  List<InventoryMovementType> get _options => widget.entry
      ? const <InventoryMovementType>[
          InventoryMovementType.purchase,
          InventoryMovementType.adjustmentIn,
          InventoryMovementType.transferIn,
        ]
      : const <InventoryMovementType>[
          InventoryMovementType.loss,
          InventoryMovementType.adjustmentOut,
          InventoryMovementType.transferOut,
        ];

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
      setState(() => _error = 'Indiquez la quantité.');
      return;
    }

    final userContext = ref.read(userContextProvider).value;
    final organizationId = userContext?.organizationId;
    if (organizationId == null) {
      setState(() => _error = 'Votre organisation n’a pas pu être déterminée.');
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
            type: _type,
            quantity: _quantity,
            occurredOn: _occurredOn,
            // Le cout ne vaut que pour un achat : une perte n'a pas de prix
            // d'entree, et lui en donner un fausserait le cout de production.
            unitCost: _type == InventoryMovementType.purchase ? cost : null,
            currency: _type == InventoryMovementType.purchase && cost != null
                ? ref.read(workingCurrencyProvider)
                : null,
            notes: notes.isEmpty ? null : notes,
          );

      ref
        ..invalidate(stockProvider(widget.farmId))
        ..invalidate(feedStockProvider(widget.farmId))
        ..invalidate(movementsProvider(widget.farmId))
        ..invalidate(
          itemMovementsProvider((
            farmId: widget.farmId,
            itemId: widget.item.id,
          )),
        );

      if (!mounted) return;
      Navigator.of(context).pop();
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
              widget.entry ? 'Entrée de stock' : 'Sortie de stock',
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: WoussonSpacing.xs),
            Text(
              widget.item.name,
              style: theme.textTheme.bodySmall?.copyWith(
                color: WoussonColors.blueLight,
              ),
            ),
            const SizedBox(height: WoussonSpacing.lg),

            Wrap(
              spacing: WoussonSpacing.sm,
              runSpacing: WoussonSpacing.sm,
              children: <Widget>[
                for (final type in _options)
                  ChoiceChip(
                    label: Text(type.label),
                    selected: _type == type,
                    onSelected: _submitting
                        ? null
                        : (_) => setState(() => _type = type),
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
              label:
                  'Quantité en ${MeasurementUnit.labelFor(widget.item.unit).toLowerCase()}',
              controller: _quantityController,
              decimal: true,
              enabled: !_submitting,
              onChanged: (_) => setState(() {}),
            ),

            if (_type == InventoryMovementType.purchase) ...<Widget>[
              const SizedBox(height: WoussonSpacing.md),
              WoussonTextField.number(
                label: 'Coût’unitaire ($currency)',
                helper:
                    'Facultatif, mais c’est lui qui alimente le coût de '
                    'production par alvéole.',
                controller: _costController,
                decimal: true,
                enabled: !_submitting,
              ),
            ],

            const SizedBox(height: WoussonSpacing.md),
            WoussonTextField(
              label: 'Note',
              helper: 'Facultatif. Fournisseur, motif de la perte.',
              controller: _notesController,
              enabled: !_submitting,
            ),
            const SizedBox(height: WoussonSpacing.md),

            WoussonDateField(
              label: 'Date du mouvement',
              value: _occurredOn,
              enabled: !_submitting,
              onPicked: (d) => setState(() => _occurredOn = d),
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
              label: 'Enregistrer',
              icon: Icons.check,
              expanded: true,
              loading: _submitting,
              onPressed: _submitting || _quantity <= 0 ? null : _submit,
            ),
          ],
        ),
      ),
    );
  }
}

/// Creation d'un article de stock.
class NewItemSheet extends ConsumerStatefulWidget {
  const NewItemSheet({required this.farmId, super.key});

  final String farmId;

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

  /// Ce que cet aliment nourrit. Obligatoire en base : un aliment sans
  /// categorie ne serait imputable a personne (ADR-021).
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
      setState(() => _error = 'Donnez un nom à l’article.');
      return;
    }

    final userContext = ref.read(userContextProvider).value;
    final organizationId = userContext?.organizationId;
    if (organizationId == null) {
      setState(() => _error = 'Votre organisation n’a pas pu être déterminée.');
      return;
    }

    setState(() {
      _submitting = true;
      _error = null;
    });

    try {
      await ref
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

      ref.invalidate(stockProvider(widget.farmId));
      if (_category == InventoryCategory.feed) {
        ref.invalidate(feedStockProvider(widget.farmId));
      }

      if (!mounted) return;
      Navigator.of(context).pop();
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _error = describeFailure(
          error,
          action: 'L’article n’a pas pu être créé.',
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
            Text('Nouvel article', style: theme.textTheme.titleMedium),
            const SizedBox(height: WoussonSpacing.lg),

            Wrap(
              spacing: WoussonSpacing.sm,
              runSpacing: WoussonSpacing.sm,
              children: <Widget>[
                for (final category in InventoryCategory.values)
                  ChoiceChip(
                    label: Text(category.label),
                    selected: _category == category,
                    onSelected: _submitting
                        ? null
                        : (_) => setState(() => _category = category),
                  ),
              ],
            ),
            const SizedBox(height: WoussonSpacing.lg),

            WoussonTextField(
              label: 'Nom',
              controller: _nameController,
              enabled: !_submitting,
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: WoussonSpacing.md),
            WoussonUnitField(
              label: 'Unité de tenue du stock',
              value: _unit,
              enabled: !_submitting,
              onChanged: (unit) => setState(() => _unit = unit),
            ),
            const SizedBox(height: WoussonSpacing.md),
            WoussonTextField.number(
              label: 'Seuil d’alerte',
              helper: 'Facultatif. En dessous, l’écran prévient.',
              controller: _thresholdController,
              decimal: true,
              enabled: !_submitting,
            ),

            if (_category == InventoryCategory.feed) ...<Widget>[
              const SizedBox(height: WoussonSpacing.md),
              CategoryChoice(
                label: 'NOURRIT',
                value: _fed,
                enabled: !_submitting,
                onChanged: (value) =>
                    setState(() => _fed = value ?? LivestockCategory.layer),
              ),
              const SizedBox(height: WoussonSpacing.md),
              WoussonTextField.number(
                label: 'Ration par ${_fed.one} et par jour',
                helper:
                    'En unité de stock. Par exemple 0,12 kg pour une pondeuse, '
                    '0,045 kg pour un poussin. C’est elle qui '
                    'donne l’autonomie en jours.',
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
              label: 'Créer l’article',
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

/// Ouvre la creation d'un article.
void showNewItemSheet(BuildContext context, {required String farmId}) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (_) => NewItemSheet(farmId: farmId),
  );
}
