import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../app/providers.dart';
import '../../../app/theme/wousson_colors.dart';
import '../../../app/theme/wousson_theme.dart';
import '../../../core/errors/user_message.dart';
import '../../../core/i18n/l10n.dart';
import '../../../core/money/currency.dart';
import '../../../shared/utils/french_number.dart';
import '../../../shared/widgets/wousson_button.dart';
import '../../../shared/widgets/wousson_date_field.dart';
import '../../../shared/widgets/wousson_notification.dart';
import '../../../shared/widgets/wousson_text_field.dart';
import '../../contacts/domain/contact.dart';
import '../../contacts/presentation/contact_field.dart';
import '../../contacts/presentation/contacts_providers.dart';
import '../../insights/presentation/insights_providers.dart'
    show financeMetricsProvider, productionCostProvider;
import '../../inventory/domain/inventory.dart';
import '../../inventory/presentation/inventory_providers.dart';
import '../../inventory/presentation/movement_sheet.dart' show showNewItemSheet;
import '../../inventory/presentation/stock_format.dart';
import '../../livestock/domain/livestock_category.dart';
import '../../livestock/presentation/category_choice.dart';
import '../data/finance_repository.dart';
import '../domain/finance.dart';
import '../domain/justificatif.dart';
import '../domain/period_closure.dart';
import 'finance_providers.dart';
import 'justificatifs_sheet.dart';

/// Saisie ou reprise d'une depense.
///
/// CONFIRMEE DES L'ENREGISTREMENT, comme une vente. Le brouillon servait a
/// relire avant que la ligne ne fige ; depuis l'ADR-016, c'est la cloture du
/// mois qui fige, et une depense confirmee se corrige ici tant que son mois
/// est ouvert. La feuille refuse d'envoyer vers un mois clos, plutot que de
/// laisser le serveur le dire apres coup.
///
/// UNE DEPENSE D'ALIMENT FAIT ENTRER L'ALIMENT EN STOCK (ADR-036). Elle
/// designe un article et ce qui a ete livre ; le serveur ecrit la depense et
/// l'entree dans une transaction. Enregistrer veut dire « recu ».
///
/// La meme feuille sert a creer et a corriger. Un ecran separe pour la
/// reprise dupliquerait les memes champs et les memes controles, avec une
/// chance de les faire diverger.
class ExpenseSheet extends ConsumerStatefulWidget {
  const ExpenseSheet({required this.farmId, this.existing, super.key});

  final String farmId;

  /// Depense a reprendre. `null` pour une nouvelle saisie.
  final Expense? existing;

  @override
  ConsumerState<ExpenseSheet> createState() => _ExpenseSheetState();
}

class _ExpenseSheetState extends ConsumerState<ExpenseSheet> {
  late final _amountController = TextEditingController(
    text: switch (widget.existing) {
      final e? => amountInputText(e.amount, e.currency),
      null => '',
    },
  );
  late final _supplierController = TextEditingController(
    text: widget.existing?.supplier ?? '',
  );
  late final _descriptionController = TextEditingController(
    text: widget.existing?.description ?? '',
  );
  late final _countController = TextEditingController(
    text: switch (widget.existing?.packageCount) {
      final n? => formatQuantity(n).replaceAll(' ', ''),
      null => '',
    },
  );
  late final _sizeController = TextEditingController(
    text: switch (widget.existing?.packageSize) {
      final n? => formatQuantity(n).replaceAll(' ', ''),
      null => '',
    },
  );
  final _reasonController = TextEditingController();

  late ExpenseCategory _category =
      widget.existing?.category ?? ExpenseCategory.feed;
  late DateTime _incurredOn = widget.existing?.incurredOn ?? DateTime.now();

  /// Commune (`null`) par defaut : c'est le seul choix jamais faux.
  late LivestockCategory? _livestock = widget.existing?.livestockCategory;

  /// Article achete. Fixe une fois l'achat enregistre : la correction ne
  /// change que la quantite et le prix.
  late String? _itemId = widget.existing?.purchaseItemId;

  /// Contenant choisi. Nul : en vrac, dans [_bulkUnit].
  late PackageContainer? _container = PackageContainer.tryFromWire(
    widget.existing?.packageContainer,
  );

  /// Unite du vrac, ou de la contenance d'un contenant.
  late String? _unit = widget.existing?.packageUnit;

  /// Le meme d'un essai a l'autre : un double appui n'enregistre qu'un achat.
  final String _operationId = const Uuid().v4();

  bool _submitting = false;
  String? _error;

  /// Photos choisies avant l'enregistrement, envoyées une fois la dépense
  /// créée : une pièce ne se rattache qu'à une dépense qui existe.
  final List<PickedJustificatif> _photos = <PickedJustificatif>[];

  /// Fiche du fournisseur. En reprise, retrouvee dans le carnet.
  Contact? _supplierContact;
  late bool _supplierResolved = widget.existing?.contactId == null;

  bool get _isEditing => widget.existing != null;

  /// Achat d'aliment : nouvelle depense d'aliment, ou depense deja liee a
  /// une entree. Une ancienne depense d'aliment ne le devient pas.
  bool get _isPurchase => switch (widget.existing) {
    final e? => e.isStockPurchase,
    null => _category == ExpenseCategory.feed,
  };

  @override
  void dispose() {
    _amountController.dispose();
    _supplierController.dispose();
    _descriptionController.dispose();
    _countController.dispose();
    _sizeController.dispose();
    _reasonController.dispose();
    super.dispose();
  }

  double? _parse(TextEditingController c) =>
      double.tryParse(c.text.trim().replaceAll(' ', '').replaceAll(',', '.'));

  double? get _amount => _parse(_amountController);

  InventoryItem? _item(List<StockLine> feed) =>
      feed.where((l) => l.item.id == _itemId).firstOrNull?.item;

  /// Ce qui a ete livre, tel que l'utilisateur l'a decrit.
  FeedPackaging? _packaging(InventoryItem item) {
    final count = _parse(_countController);
    final unit = _unit ?? _units(item).first;
    if (count == null || count <= 0) return null;
    if (_container == null) return FeedPackaging(count: count, unit: unit);
    final size = _parse(_sizeController);
    if (size == null || size <= 0) return null;
    return FeedPackaging(
      count: count,
      unit: _containerUnit(item),
      size: size,
      container: _container,
    );
  }

  Future<void> _submit(List<StockLine> feed) async {
    final amount = _amount;
    if (amount == null || amount <= 0) {
      setState(() => _error = context.l10n.finExpEnterAmount);
      return;
    }

    final userContext = ref.read(userContextProvider).value;
    final organizationId = userContext?.organizationId;
    if (organizationId == null) {
      setState(() => _error = context.l10n.prodOrgUnknown);
      return;
    }

    final item = _item(feed);
    final packaging = item == null ? null : _packaging(item);
    if (_isPurchase && (packaging?.receivedIn(item!.unit) == null)) {
      setState(() => _error = context.l10n.finFeedPurchaseIncomplete);
      return;
    }

    setState(() {
      _submitting = true;
      _error = null;
    });

    final repository = ref.read(financeRepositoryProvider);
    final supplier = _supplierContact?.name ?? _supplierController.text.trim();
    final description = _descriptionController.text.trim();

    try {
      final existing = widget.existing;
      Expense? created;
      if (existing == null && _isPurchase) {
        created = await repository.recordFeedPurchase(
          farmId: widget.farmId,
          itemId: item!.id,
          amount: amount,
          incurredOn: _incurredOn,
          packaging: packaging!,
          operationId: _operationId,
          livestockCategory: _livestock,
          supplier: supplier.isEmpty ? null : supplier,
          description: description.isEmpty ? null : description,
        );
      } else if (existing == null) {
        created = await repository.createExpense(
          organizationId: organizationId,
          farmId: widget.farmId,
          category: _category,
          amount: amount,
          currency: ref.read(workingCurrencyProvider),
          incurredOn: _incurredOn,
          supplier: supplier.isEmpty ? null : supplier,
          description: description.isEmpty ? null : description,
          livestockCategory: _livestock,
        );
      } else if (existing.isStockPurchase) {
        await repository.correctFeedPurchase(
          existing,
          amount: amount,
          incurredOn: _incurredOn,
          packaging: packaging!,
          reason: _reasonController.text.trim(),
          operationId: _operationId,
          livestockCategory: _livestock,
          supplier: supplier.isEmpty ? null : supplier,
          description: description.isEmpty ? null : description,
        );
      } else {
        final updated = await repository.updateExpense(
          existing,
          category: _category,
          amount: amount,
          incurredOn: _incurredOn,
          supplier: supplier.isEmpty ? null : supplier,
          description: description.isEmpty ? null : description,
          livestockCategory: (value: _livestock),
        );
        // Un brouillon d'avant ce changement se confirme a sa reprise :
        // aucun autre geste ne le ferait plus entrer dans les comptes.
        if (updated.status == FinancialStatus.draft) {
          await repository.confirmExpense(updated);
        }
      }

      // Le rattachement ne change aucun montant : il suit l'enregistrement,
      // y compris pour l'achat d'aliment, que sa fonction ecrit seule.
      // La dépense est déjà écrite : un rattachement raté ne doit pas se
      // lire comme un échec, sinon l'utilisateur ressaisit l'achat.
      final savedId = created?.id ?? existing?.id;
      final contactId = _supplierContact?.id;
      var unlinked = false;
      if (savedId != null && contactId != existing?.contactId) {
        try {
          await ref
              .read(contactsRepositoryProvider)
              .linkExpense(savedId, contactId);
          invalidateContacts(ref, contactId: contactId ?? existing?.contactId);
        } on Object catch (error) {
          debugPrint('Rattachement non enregistré : ${error.runtimeType}');
          unlinked = true;
        }
      }

      ref
        ..invalidate(expensesProvider)
        ..invalidate(expenseTotalsProvider)
        ..invalidate(financeMetricsProvider)
        ..invalidate(productionCostProvider);
      if (_isPurchase) invalidateStock(ref, widget.farmId);

      // La dépense est enregistrée : un envoi raté ne l'annule pas, il se dit.
      var unsent = 0;
      if (created != null) {
        for (final photo in _photos) {
          try {
            await repository.attachToExpense(
              organizationId: created.organizationId,
              expenseId: created.id,
              fileName: photo.fileName,
              bytes: photo.bytes,
              mimeType: photo.mimeType,
            );
          } on Object catch (error) {
            debugPrint('Justificatif non envoyé : $error');
            unsent++;
          }
        }
        if (_photos.isNotEmpty) ref.invalidate(expensesProvider);
      }

      if (!mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      final unsentMessage = context.l10n.finProofUnsent(unsent);
      final unlinkedMessage = context.l10n.finExpContactNotLinked;
      Navigator.of(context).pop();
      if (unsent > 0) {
        messenger.showSnackBar(SnackBar(content: Text(unsentMessage)));
      } else if (unlinked) {
        messenger.showSnackBar(SnackBar(content: Text(unlinkedMessage)));
      }
    } on FinanceEntryLocked catch (locked) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _error = locked.message;
      });
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _error = describeFailure(
          error,
          action: context.l10n.finExpSaveFailedAction,
        ).message;
      });
    }
  }

  Future<void> _addPhoto() async {
    final picked = await pickJustificatif(context);
    if (picked == null || !mounted) return;
    if (isJustificatifTooLarge(picked.bytes.length)) {
      setState(() => _error = context.l10n.finProofTooLarge);
      return;
    }
    setState(() {
      _error = null;
      _photos.add(picked);
    });
  }

  Future<void> _newItem() async {
    final created = await showNewItemSheet(
      context,
      farmId: widget.farmId,
      feedOnly: true,
    );
    if (created == null || !mounted) return;
    // La liste se relit ; l'article est choisi sans attendre.
    setState(() => _select(created));
  }

  void _select(InventoryItem item) {
    _itemId = item.id;
    final units = _units(item);
    if (_unit == null || !units.contains(_unit)) _unit = units.first;
    if (_containerFor(item) == null) _container = null;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l = context.l10n;
    final currency = ref.watch(workingCurrencyProvider);
    if (!_supplierResolved) {
      final all = ref.watch(contactsProvider).value;
      if (all != null) {
        _supplierResolved = true;
        _supplierContact = all
            .where((c) => c.id == widget.existing?.contactId)
            .firstOrNull;
      }
    }
    final feed =
        ref.watch(feedStockProvider(widget.farmId)).value ??
        const <StockLine>[];
    final item = _item(feed);
    final packaging = item == null ? null : _packaging(item);
    final received = packaging?.receivedIn(item!.unit);
    final amount = _amount;

    // Dit avant l'envoi, pas apres. Le serveur refusera de toute facon ;
    // l'annoncer ici evite de saisir une depense entiere pour apprendre
    // ensuite qu'elle n'a nulle part ou aller.
    final closedMonth = ref
        .watch(closureCalendarProvider(widget.farmId))
        .isClosed(_incurredOn);
    final correctingPurchase = widget.existing?.isStockPurchase ?? false;
    final blocked =
        _submitting ||
        (amount ?? 0) <= 0 ||
        closedMonth ||
        (_isPurchase && received == null) ||
        (correctingPurchase && _reasonController.text.trim().isEmpty);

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
              _isEditing ? l.finExpResume : l.finExpNew,
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: WoussonSpacing.lg),

            Text(
              l.finExpCategory,
              style: theme.textTheme.labelSmall?.copyWith(
                color: WoussonColors.textMuted,
              ),
            ),
            const SizedBox(height: WoussonSpacing.sm),
            Wrap(
              spacing: WoussonSpacing.sm,
              runSpacing: WoussonSpacing.sm,
              children: <Widget>[
                for (final category in ExpenseCategory.values)
                  ChoiceChip(
                    label: Text(category.labelIn(l)),
                    selected: _category == category,
                    // Un achat enregistre reste un achat d'aliment : son
                    // entree de stock en depend.
                    onSelected: _submitting || correctingPurchase
                        ? null
                        : (_) => setState(() => _category = category),
                  ),
              ],
            ),
            const SizedBox(height: WoussonSpacing.lg),

            CategoryChoice(
              label: l.finExpAttachedTo,
              value: _livestock,
              sharedLabel: l.finExpShared,
              enabled: !_submitting,
              onChanged: (value) => setState(() => _livestock = value),
            ),
            const SizedBox(height: WoussonSpacing.xs),
            Text(
              switch (_livestock) {
                LivestockCategory.chick => l.finExpHintChicks,
                LivestockCategory.layer => l.finExpHintLayers,
                null => l.finExpHintShared,
              },
              style: theme.textTheme.bodySmall?.copyWith(
                color: WoussonColors.textMuted,
              ),
            ),
            const SizedBox(height: WoussonSpacing.lg),

            if (_isPurchase) ...<Widget>[
              _PurchaseFields(
                feed: feed,
                item: item,
                itemLocked: correctingPurchase,
                container: _container,
                unit: _unit,
                countController: _countController,
                sizeController: _sizeController,
                enabled: !_submitting,
                onItem: (value) => setState(() => _select(value)),
                onNewItem: correctingPurchase ? null : _newItem,
                onContainer: (value) => setState(() {
                  _container = value;
                  if (value == null && item != null) _unit = _units(item).first;
                }),
                onUnit: (value) => setState(() => _unit = value),
                onChanged: () => setState(() {}),
              ),
              const SizedBox(height: WoussonSpacing.lg),
            ],

            WoussonTextField.number(
              label: l.finExpAmount(currency),
              controller: _amountController,
              enabled: !_submitting,
              onChanged: (_) => setState(() {}),
            ),

            if (_isPurchase && item != null) ...<Widget>[
              const SizedBox(height: WoussonSpacing.sm),
              _PurchaseSummary(
                received: received,
                unit: stockUnitLabel(item.unit, l),
                amount: amount,
                currency: currency,
              ),
            ],
            const SizedBox(height: WoussonSpacing.md),

            ContactField(
              role: ContactRole.supplier,
              label: l.finExpSupplier,
              helper: l.finOptional,
              selected: _supplierContact,
              nameController: _supplierController,
              enabled: !_submitting,
              onSelected: (c) => setState(() => _supplierContact = c),
            ),
            const SizedBox(height: WoussonSpacing.md),

            WoussonTextField(
              label: l.finExpDescription,
              helper: l.finExpDescriptionHelper,
              controller: _descriptionController,
              maxLines: 2,
              enabled: !_submitting,
            ),
            const SizedBox(height: WoussonSpacing.md),

            WoussonDateField(
              label: l.finExpDate,
              value: _incurredOn,
              enabled: !_submitting,
              onPicked: (d) => setState(() => _incurredOn = d),
            ),

            if (correctingPurchase) ...<Widget>[
              const SizedBox(height: WoussonSpacing.md),
              WoussonTextField(
                label: l.stkJustification,
                helper: l.finFeedCorrectionHelper,
                controller: _reasonController,
                maxLines: 2,
                enabled: !_submitting,
                onChanged: (_) => setState(() {}),
              ),
            ],

            if (closedMonth) ...<Widget>[
              const SizedBox(height: WoussonSpacing.md),
              WoussonNotification(
                message: l.finMonthClosedNoEntry(formatMonth(_incurredOn)),
              ),
            ],

            if (!_isEditing) ...<Widget>[
              const SizedBox(height: WoussonSpacing.md),
              _PendingPhotos(
                photos: _photos,
                onAdd: _submitting ? null : _addPhoto,
                onRemove: (photo) => setState(() => _photos.remove(photo)),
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
              label: _isEditing
                  ? l.prodSaveCorrection
                  : (_isPurchase ? l.finFeedPurchaseSave : l.finSaveExpense),
              icon: Icons.check,
              expanded: true,
              loading: _submitting,
              onPressed: blocked ? null : () => _submit(feed),
            ),
          ],
        ),
      ),
    );
  }
}

/// Unites de vrac compatibles avec l'article : la masse passe du kilo a la
/// tonne, le reste ne se convertit qu'en lui-meme.
List<String> _units(InventoryItem item) {
  final unit = canonicalUnit(item.unit);
  return switch (unit) {
    'kg' || 'tonne' => const <String>['kg', 'tonne'],
    _ => <String>[item.unit],
  };
}

/// Le contenant qu'un article peut recevoir : sacs pour la masse, bidons
/// pour le volume. Nul : en vrac seulement.
PackageContainer? _containerFor(InventoryItem item) =>
    switch (canonicalUnit(item.unit)) {
      'kg' || 'tonne' => PackageContainer.bag,
      'litre' => PackageContainer.can,
      _ => null,
    };

/// Unite de la contenance : le kilo pour un sac, le litre pour un bidon.
String _containerUnit(InventoryItem item) =>
    _containerFor(item) == PackageContainer.can ? 'litre' : 'kg';

const Map<PackageContainer, List<double>> _presets =
    <PackageContainer, List<double>>{
      PackageContainer.bag: <double>[10, 25, 50],
      PackageContainer.can: <double>[5, 10, 20],
    };

class _PurchaseFields extends StatelessWidget {
  const _PurchaseFields({
    required this.feed,
    required this.item,
    required this.itemLocked,
    required this.container,
    required this.unit,
    required this.countController,
    required this.sizeController,
    required this.enabled,
    required this.onItem,
    required this.onNewItem,
    required this.onContainer,
    required this.onUnit,
    required this.onChanged,
  });

  final List<StockLine> feed;
  final InventoryItem? item;
  final bool itemLocked;
  final PackageContainer? container;
  final String? unit;
  final TextEditingController countController;
  final TextEditingController sizeController;
  final bool enabled;
  final ValueChanged<InventoryItem> onItem;
  final VoidCallback? onNewItem;
  final ValueChanged<PackageContainer?> onContainer;
  final ValueChanged<String> onUnit;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final current = item;
    final possible = current == null ? null : _containerFor(current);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Expanded(
              child: DropdownButtonFormField<String>(
                // Un article cree depuis la feuille doit s'y afficher choisi.
                key: ValueKey<String?>(current?.id),
                initialValue: current?.id,
                isExpanded: true,
                decoration: InputDecoration(
                  labelText: l.finFeedItem,
                  border: const OutlineInputBorder(),
                ),
                hint: Text(l.feedChoose),
                items: <DropdownMenuItem<String>>[
                  for (final line in feed)
                    DropdownMenuItem<String>(
                      value: line.item.id,
                      child: Text(
                        line.item.name,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: !enabled || itemLocked
                    ? null
                    : (id) {
                        final chosen = feed
                            .where((line) => line.item.id == id)
                            .firstOrNull
                            ?.item;
                        if (chosen != null) onItem(chosen);
                      },
              ),
            ),
            if (onNewItem != null) ...<Widget>[
              const SizedBox(width: WoussonSpacing.sm),
              TextButton.icon(
                onPressed: enabled ? onNewItem : null,
                icon: const Icon(Icons.add),
                label: Text(l.invNewItem),
              ),
            ],
          ],
        ),

        if (current != null) ...<Widget>[
          const SizedBox(height: WoussonSpacing.md),
          Text(
            l.finFeedPackaging,
            style: theme.textTheme.labelSmall?.copyWith(
              color: WoussonColors.textMuted,
            ),
          ),
          const SizedBox(height: WoussonSpacing.sm),
          Wrap(
            spacing: WoussonSpacing.sm,
            runSpacing: WoussonSpacing.sm,
            children: <Widget>[
              for (final u in _units(current))
                ChoiceChip(
                  label: Text(stockUnitLabel(u, l)),
                  selected:
                      container == null && (unit ?? _units(current).first) == u,
                  onSelected: enabled
                      ? (_) {
                          onContainer(null);
                          onUnit(u);
                        }
                      : null,
                ),
              if (possible != null)
                ChoiceChip(
                  label: Text(
                    possible == PackageContainer.bag ? l.stkBags : l.stkCans,
                  ),
                  selected: container == possible,
                  onSelected: enabled ? (_) => onContainer(possible) : null,
                ),
            ],
          ),
          const SizedBox(height: WoussonSpacing.md),
          WoussonTextField.number(
            label: container == null
                ? l.finFeedQuantity(
                    stockUnitLabel(unit ?? _units(current).first, l),
                  )
                : l.finFeedContainerCount,
            controller: countController,
            decimal: true,
            enabled: enabled,
            onChanged: (_) => onChanged(),
          ),
          if (container != null) ...<Widget>[
            const SizedBox(height: WoussonSpacing.md),
            Wrap(
              spacing: WoussonSpacing.sm,
              runSpacing: WoussonSpacing.sm,
              children: <Widget>[
                for (final preset in _presets[container]!)
                  ChoiceChip(
                    label: Text(
                      '${formatQuantity(preset)} ${stockUnitLabel(_containerUnit(current), l)}',
                    ),
                    selected:
                        double.tryParse(
                          sizeController.text.replaceAll(',', '.'),
                        ) ==
                        preset,
                    onSelected: enabled
                        ? (_) {
                            sizeController.text = formatQuantity(preset);
                            onChanged();
                          }
                        : null,
                  ),
              ],
            ),
            const SizedBox(height: WoussonSpacing.sm),
            WoussonTextField.number(
              label: l.finFeedContainerSize(
                stockUnitLabel(_containerUnit(current), l),
              ),
              helper: l.finFeedContainerSizeHelper,
              controller: sizeController,
              decimal: true,
              enabled: enabled,
              onChanged: (_) => onChanged(),
            ),
          ],
        ],
      ],
    );
  }
}

/// Ce qui entrera en stock et ce que coute l'unite, avant l'envoi. Le
/// serveur refait le calcul : ceci n'est qu'un apercu.
class _PurchaseSummary extends StatelessWidget {
  const _PurchaseSummary({
    required this.received,
    required this.unit,
    required this.amount,
    required this.currency,
  });

  final double? received;
  final String unit;
  final double? amount;
  final String currency;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final q = received;
    final a = amount;

    return Container(
      padding: const EdgeInsets.all(WoussonSpacing.md),
      decoration: BoxDecoration(
        color: WoussonColors.neutralPaper,
        borderRadius: BorderRadius.circular(WoussonRadius.card),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            q == null
                ? l.finFeedReceivedUnknown
                : l.finFeedReceived('${formatQuantity(q)} $unit'),
            style: theme.textTheme.bodyMedium,
          ),
          const SizedBox(height: WoussonSpacing.xs),
          Text(
            q == null || a == null || a <= 0
                ? l.finFeedUnitCostUnknown
                : l.finFeedUnitCost(
                    l.stkPerUnit(
                      '${formatQuantity(feedUnitCost(a, q))} $currency',
                      unit,
                    ),
                  ),
            style: theme.textTheme.bodySmall?.copyWith(
              color: WoussonColors.textMuted,
            ),
          ),
        ],
      ),
    );
  }
}

/// Photos à joindre, avant que la dépense n'existe.
class _PendingPhotos extends StatelessWidget {
  const _PendingPhotos({
    required this.photos,
    required this.onAdd,
    required this.onRemove,
  });

  static const double _size = 64;

  final List<PickedJustificatif> photos;
  final VoidCallback? onAdd;
  final ValueChanged<PickedJustificatif> onRemove;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        if (photos.isNotEmpty) ...<Widget>[
          Wrap(
            spacing: WoussonSpacing.sm,
            runSpacing: WoussonSpacing.sm,
            children: <Widget>[
              for (final photo in photos)
                Stack(
                  children: <Widget>[
                    ClipRRect(
                      borderRadius: BorderRadius.circular(
                        WoussonRadius.control,
                      ),
                      child: Image.memory(
                        photo.bytes,
                        width: _size,
                        height: _size,
                        fit: BoxFit.cover,
                        semanticLabel: photo.fileName,
                      ),
                    ),
                    Positioned(
                      top: 0,
                      right: 0,
                      child: IconButton(
                        tooltip: l.finProofRemove,
                        visualDensity: VisualDensity.compact,
                        icon: const Icon(Icons.close, size: 16),
                        style: IconButton.styleFrom(
                          backgroundColor: WoussonColors.white,
                        ),
                        onPressed: () => onRemove(photo),
                      ),
                    ),
                  ],
                ),
            ],
          ),
          const SizedBox(height: WoussonSpacing.sm),
        ],
        if (photos.length < maxJustificatifsPerExpense)
          WoussonButton.secondary(
            label: l.finProofAdd,
            icon: Icons.add_a_photo_outlined,
            onPressed: onAdd,
          )
        else
          Text(
            l.finProofLimit,
            style: Theme.of(
              context,
            ).textTheme.bodySmall?.copyWith(color: WoussonColors.textMuted),
          ),
      ],
    );
  }
}
