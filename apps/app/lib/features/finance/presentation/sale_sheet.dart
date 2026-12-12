import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../app/providers.dart';
import '../../../app/theme/wousson_colors.dart';
import '../../../app/theme/wousson_theme.dart';
import '../../../core/errors/user_message.dart';
import '../../../core/i18n/l10n.dart';
import '../../../shared/models/measurement_unit.dart';
import '../../../shared/utils/french_number.dart' show formatTrays;
import '../../../shared/widgets/wousson_button.dart';
import '../../../shared/widgets/wousson_date_field.dart';
import '../../../shared/widgets/wousson_notification.dart';
import '../../../shared/widgets/wousson_text_field.dart';
import '../../../shared/widgets/wousson_unit_field.dart';
import '../../contacts/domain/contact.dart';
import '../../contacts/presentation/contact_field.dart';
import '../../contacts/presentation/contacts_providers.dart';
import '../../insights/presentation/insights_providers.dart'
    show financeMetricsProvider;
import '../../insights/presentation/metric_widgets.dart' show formatAmountValue;
import '../../livestock/presentation/livestock_providers.dart';
import '../../notifications/presentation/notifications_providers.dart';
import '../domain/amount_entry.dart';
import '../domain/egg_stock.dart';
import '../domain/finance.dart';
import '../domain/period_closure.dart';
import 'finance_providers.dart';

/// Enregistrement d'une vente.
///
/// LE CLIENT SE CHOISIT DANS LE CARNET, ou se tape (ADR-049). Une vente
/// payee comptant n'exige pas de fiche : un acheteur de marche ne revient
/// pas forcement. Une vente a credit, si : une creance sans client ne se
/// relance pas, et `record_sale` la refuse.
///
/// PAYE OU CREDIT N'EST PAS UN INTERRUPTEUR. C'est le montant deja regle
/// qui le decide : zero fait une creance, le total fait une vente payee, et
/// entre les deux un reglement partiel, le cas le plus frequent sur un
/// marche. Un statut stocke mentirait des le premier versement.
///
/// UNE CORRECTION NE TOUCHE PAS AUX REGLEMENTS. En reprise, la section
/// « Reglement » disparait : elle sert a encaisser au moment de la vente,
/// et la rejouer creerait un second encaissement au lieu de corriger le
/// premier. Les reglements se tiennent depuis la feuille dediee.
class SaleSheet extends ConsumerStatefulWidget {
  const SaleSheet({required this.farmId, this.existing, super.key});

  final String farmId;

  /// Vente a corriger. `null` pour une nouvelle saisie.
  final Sale? existing;

  @override
  ConsumerState<SaleSheet> createState() => _SaleSheetState();
}

class _SaleSheetState extends ConsumerState<SaleSheet> {
  late final _quantityController = _prefill(widget.existing?.quantity);
  late final _priceController = _prefill(widget.existing?.unitPrice);
  late final _totalController = _prefill(widget.existing?.totalAmount);
  late final _customerNameController = TextEditingController(
    text: widget.existing?.customerName ?? '',
  );
  late final _customerPhoneController = TextEditingController(
    text: widget.existing?.customerPhone ?? '',
  );
  final _paidController = TextEditingController();

  /// Pondeuses qui quittent le cheptel avec une vente de reforme
  /// (ADR-044). Elles suivent la quantite tant qu'elle se compte en poules
  /// et que personne n'a touche ce champ : une reforme vendue au kilo dit
  /// son nombre de betes a part.
  late final _culledController = TextEditingController(
    text: widget.existing?.culledCount?.toString() ?? '',
  );
  late bool _culledEdited = widget.existing?.culledCount != null;

  late SaleType _type = widget.existing?.type ?? SaleType.eggs;
  late String _unit = widget.existing?.unit ?? _type.defaultUnit;
  late DateTime _occurredOn = widget.existing?.occurredOn ?? DateTime.now();
  PaymentMethod _method = PaymentMethod.cash;

  /// Fiche choisie. En reprise, retrouvee dans le carnet a son chargement.
  Contact? _contact;
  late bool _contactResolved = widget.existing?.contactId == null;

  /// Le meme d'un essai a l'autre : un double appui n'enregistre qu'une vente.
  final String _operationId = const Uuid().v4();

  bool _submitting = false;
  String? _error;

  bool get _isEditing => widget.existing != null;

  static TextEditingController _prefill(double? value) {
    if (value == null) return TextEditingController();
    final rounded = AmountEntry.round2(value);
    return TextEditingController(
      text: rounded == rounded.roundToDouble()
          ? rounded.toStringAsFixed(0)
          : rounded.toStringAsFixed(2),
    );
  }

  @override
  void dispose() {
    _quantityController.dispose();
    _priceController.dispose();
    _totalController.dispose();
    _customerNameController.dispose();
    _customerPhoneController.dispose();
    _paidController.dispose();
    _culledController.dispose();
    super.dispose();
  }

  double? _parse(TextEditingController c) =>
      double.tryParse(c.text.trim().replaceAll(' ', '').replaceAll(',', '.'));

  double get _quantity => _parse(_quantityController) ?? 0;
  double get _unitPrice => _parse(_priceController) ?? 0;
  double get _paid => _parse(_paidController) ?? 0;
  int? get _culled => int.tryParse(_culledController.text.trim());

  /// Les œufs demandés, `null` dans une unité qui ne s'y ramène pas.
  int? get _requestedEggs => switch (MeasurementUnit.fromWire(_unit)) {
    MeasurementUnit.tray => (_quantity * 30).round(),
    MeasurementUnit.piece => _quantity.round(),
    _ => null,
  };
  bool get _isCull => _type == SaleType.cullHens;

  /// Recopie la quantite dans le nombre de betes, tant qu'elle se compte
  /// en poules et que le champ n'a pas ete saisi a la main.
  void _followQuantity() {
    if (!_isCull || _culledEdited) return;
    if (MeasurementUnit.fromWire(_unit) != MeasurementUnit.hen) return;
    final q = _quantity;
    _culledController.text = q > 0 && q == q.roundToDouble()
        ? q.toInt().toString()
        : '';
  }

  /// Les trois montants, tels qu'ils sont saisis.
  AmountEntry get _amounts => AmountEntry(
    quantity: _parse(_quantityController),
    unitPrice: _parse(_priceController),
    total: _parse(_totalController),
  );

  /// Le total REELLEMENT enregistre, arrondi du prix unitaire compris.
  double get _storedTotal => _amounts.storedTotal ?? 0;

  /// Recalcule le champ manquant. La REGLE vit dans `AmountEntry` ; ici on
  /// ne fait que reporter le resultat dans les champs de texte.
  void _derive(AmountField edited) {
    final before = _amounts;
    final after = before.derive(edited);

    if (edited != AmountField.quantity && after.quantity != before.quantity) {
      _write(_quantityController, after.quantity!);
    }
    if (edited != AmountField.unitPrice &&
        after.unitPrice != before.unitPrice) {
      _write(_priceController, after.unitPrice!);
    }
    if (edited != AmountField.total && after.total != before.total) {
      _write(_totalController, after.total!);
    }
  }

  /// « Nombre d alveoles », « Nombre de poules », « Quantite ».
  ///
  /// POUR LES ALVEOLES, RIEN D'AUTRE QUE LES ALVEOLES. La ferme vend des
  /// alveoles et les compte en alveoles ; ajouter « soit 360 oeufs »
  /// obligerait le lecteur a choisir lequel des deux nombres est celui
  /// qu'on lui demande.
  String get _quantityLabel {
    final unit = MeasurementUnit.fromWire(_unit);
    if (unit == null) return context.l10n.finQuantity;

    return switch (unit) {
      MeasurementUnit.tray => context.l10n.finNumberOfTrays,
      MeasurementUnit.hen => context.l10n.finNumberOfHens,
      MeasurementUnit.bag => context.l10n.finNumberOfBags,
      MeasurementUnit.piece => context.l10n.finNumberOfUnits,
      _ => context.l10n.finQuantity,
    };
  }

  void _write(TextEditingController controller, double value) {
    final rounded = AmountEntry.round2(value);
    controller.text = rounded == rounded.roundToDouble()
        ? rounded.toStringAsFixed(0)
        : rounded.toStringAsFixed(2);
  }

  Future<void> _submit() async {
    if (_quantity <= 0) {
      setState(() => _error = context.l10n.finEnterQuantitySold);
      return;
    }
    if (_isCull && !_isEditing && (_culled ?? 0) <= 0) {
      setState(() => _error = context.l10n.finEnterCulledCount);
      return;
    }

    if (!_isEditing && _contact == null && _storedTotal - _paid > 0) {
      setState(() => _error = context.l10n.ctcCreditNeedsContact);
      return;
    }

    setState(() {
      _submitting = true;
      _error = null;
    });

    final repository = ref.read(financeRepositoryProvider);
    final contact = _contact;
    final name = contact?.name ?? _customerNameController.text.trim();
    final phone = contact == null
        ? _customerPhoneController.text.trim()
        : (contact.phone ?? '');

    try {
      final existing = widget.existing;

      if (existing != null) {
        await repository.updateSale(
          existing,
          type: _type,
          quantity: _quantity,
          unit: _unit,
          unitPrice: _unitPrice,
          occurredOn: _occurredOn,
          customerName: name.isEmpty ? null : name,
          customerPhone: phone.isEmpty ? null : phone,
          culledCount: _isCull ? _culled : null,
          contact: (id: contact?.id),
        );
      } else {
        // Vente et reglement partent ensemble : un reglement perdu ne laisse
        // plus une creance que personne n'a voulue.
        await repository.createSale(
          farmId: widget.farmId,
          type: _type,
          quantity: _quantity,
          unit: _unit,
          unitPrice: _unitPrice,
          occurredOn: _occurredOn,
          operationId: _operationId,
          contactId: contact?.id,
          customerName: name.isEmpty ? null : name,
          customerPhone: phone.isEmpty ? null : phone,
          culledCount: _isCull ? _culled : null,
          paidAmount: _paid,
          paymentMethod: _method,
        );
      }
      if (contact != null) invalidateContacts(ref, contactId: contact.id);

      ref
        ..invalidate(salesProvider(widget.farmId))
        ..invalidate(periodSalesProvider)
        ..invalidate(financeMetricsProvider)
        ..invalidate(receivablesProvider(widget.farmId))
        ..invalidate(saleBalancesProvider(widget.farmId))
        // Une reforme vendue sort des betes : le cheptel se relit.
        ..invalidate(farmPopulationProvider(widget.farmId))
        ..invalidate(livestockEventsProvider(widget.farmId))
        ..invalidate(notificationsProvider);

      if (!mounted) return;
      Navigator.of(context).pop();
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _error = describeFailure(
          error,
          action: _isEditing
              ? context.l10n.finSaleCorrectFailedAction
              : context.l10n.finSaleSaveFailedAction,
        ).message;
      });
    }
  }

  /// Le dernier prix pratique avec ce client se propose, s'il n'y a rien.
  Future<void> _selectContact(Contact? contact) async {
    setState(() => _contact = contact);
    if (contact == null || _priceController.text.trim().isNotEmpty) return;
    final price = await ref
        .read(contactsRepositoryProvider)
        .lastUnitPrice(contact.id, _type);
    if (price == null || !mounted || _priceController.text.trim().isNotEmpty) {
      return;
    }
    setState(() {
      _write(_priceController, price);
      _derive(AmountField.unitPrice);
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final currency = ref.watch(workingCurrencyProvider);
    if (!_contactResolved) {
      final all = ref.watch(contactsProvider).value;
      if (all != null) {
        _contactResolved = true;
        _contact = all
            .where((c) => c.id == widget.existing?.contactId)
            .firstOrNull;
      }
    }
    final outstanding = _storedTotal - _paid;

    // LE MOIS CLOS SE DIT AVANT L'ENVOI. Le serveur refusera de toute
    // facon ; le dire ici evite au gestionnaire de saisir une vente
    // entiere pour apprendre ensuite qu'elle n'a nulle part ou aller.
    final closedMonth = ref
        .watch(closureCalendarProvider(widget.farmId))
        .isClosed(_occurredOn);

    // Comme la sortie d'aliment : au-delà des œufs ramassés, on n'envoie pas.
    final checksEggStock = _type == SaleType.eggs && !_isEditing;
    final overEggStock =
        checksEggStock &&
        exceedsEggStock(
          requested: _requestedEggs,
          stock: ref
              .watch(
                eggStockProvider((
                  farmId: widget.farmId,
                  day: DateUtils.dateOnly(_occurredOn),
                )),
              )
              .value,
        );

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
              _isEditing
                  ? context.l10n.finCorrectSale
                  : context.l10n.finNewSale,
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: WoussonSpacing.lg),

            _Label(text: context.l10n.finProduct),
            const SizedBox(height: WoussonSpacing.sm),
            Wrap(
              spacing: WoussonSpacing.sm,
              runSpacing: WoussonSpacing.sm,
              children: <Widget>[
                for (final type in SaleType.values)
                  ChoiceChip(
                    label: Text(type.labelIn(context.l10n)),
                    selected: _type == type,
                    onSelected: _submitting
                        ? null
                        : (_) => setState(() {
                            _type = type;
                            // L'unite SUIT le produit sans s'y enfermer :
                            // l'oeuf se vend a l'alveole, la poule a la
                            // piece. La laisser inchangee produirait « 12
                            // alveoles de poules » ; l'imposer empecherait
                            // de vendre la fiente au kilo plutot qu'au sac.
                            // Elle est donc proposee, puis modifiable
                            // juste en dessous.
                            _unit = type.defaultUnit;
                            _followQuantity();
                          }),
                  ),
              ],
            ),
            const SizedBox(height: WoussonSpacing.lg),

            Row(
              children: <Widget>[
                Expanded(
                  child: WoussonTextField.number(
                    // « Nombre d alveoles », et non « Quantite (alveole) ».
                    // Le nom de l'unite dans le libelle du nombre melangeait
                    // les deux informations ; l'unite a son propre champ.
                    label: _quantityLabel,
                    controller: _quantityController,
                    decimal: true,
                    enabled: !_submitting,
                    onChanged: (_) => setState(() {
                      _derive(AmountField.quantity);
                      _followQuantity();
                    }),
                  ),
                ),
                const SizedBox(width: WoussonSpacing.md),
                Expanded(
                  child: WoussonUnitField(
                    value: _unit,
                    enabled: !_submitting,
                    onChanged: (unit) => setState(() {
                      _unit = unit;
                      _followQuantity();
                    }),
                  ),
                ),
              ],
            ),
            const SizedBox(height: WoussonSpacing.md),
            if (checksEggStock)
              _EggStockHint(
                farmId: widget.farmId,
                day: _occurredOn,
                exceeded: overEggStock,
              ),
            if (_isCull) ...<Widget>[
              WoussonTextField.number(
                label: context.l10n.finCulledCount,
                helper: context.l10n.finCulledCountHelper,
                controller: _culledController,
                enabled: !_submitting,
                onChanged: (_) => setState(() => _culledEdited = true),
              ),
              const SizedBox(height: WoussonSpacing.md),
            ],

            // TROIS CHAMPS, DEUX SUFFISENT. Prix unitaire et total se
            // deduisent l'un de l'autre des que la quantite est connue.
            Row(
              children: <Widget>[
                Expanded(
                  child: WoussonTextField.number(
                    label: context.l10n.finUnitPrice(currency),
                    controller: _priceController,
                    decimal: true,
                    enabled: !_submitting,
                    onChanged: (_) =>
                        setState(() => _derive(AmountField.unitPrice)),
                  ),
                ),
                const SizedBox(width: WoussonSpacing.md),
                Expanded(
                  child: WoussonTextField.number(
                    label: context.l10n.finTotalAmount(currency),
                    controller: _totalController,
                    decimal: true,
                    enabled: !_submitting,
                    // L'ECART S'AFFICHE SUR LE CHAMP QUI LE PRODUIT.
                    //
                    // `sales.total_amount` est une colonne GENEREE :
                    // PostgreSQL recalcule quantite x prix unitaire, prix
                    // arrondi au centieme. « 100 000 pour 3 sacs » donne
                    // 33 333,33 l'unite, donc 99 999,99 au total.
                    //
                    // Une carte « Total enregistre » portait ce message ;
                    // elle repetait un chiffre deja saisi juste au-dessus.
                    // Il vit maintenant sous le champ, et seulement quand
                    // l'ecart existe, c'est-a-dire rarement.
                    errorText: _amounts.hasDrift
                        ? context.l10n.finStoredAs(
                            formatAmountValue(
                              _amounts.storedTotal ?? 0,
                              currency,
                            ),
                            currency,
                          )
                        : null,
                    onChanged: (_) =>
                        setState(() => _derive(AmountField.total)),
                  ),
                ),
              ],
            ),
            const SizedBox(height: WoussonSpacing.lg),

            ContactField(
              role: ContactRole.customer,
              label: context.l10n.finCustomer,
              helper: context.l10n.ctcCustomerHelper,
              selected: _contact,
              nameController: _customerNameController,
              enabled: !_submitting,
              onSelected: _selectContact,
            ),
            if (_contact == null) ...<Widget>[
              const SizedBox(height: WoussonSpacing.md),
              WoussonTextField(
                label: context.l10n.commonPhone,
                helper: context.l10n.finCustomerPhoneHelper,
                controller: _customerPhoneController,
                keyboardType: TextInputType.phone,
                enabled: !_submitting,
              ),
            ],
            const SizedBox(height: WoussonSpacing.lg),

            if (!_isEditing) ...<Widget>[
              _Label(text: context.l10n.finPaymentSection),
              const SizedBox(height: WoussonSpacing.sm),
              WoussonTextField.number(
                label: context.l10n.finAlreadyPaid(currency),
                helper: context.l10n.finAlreadyPaidHelper,
                controller: _paidController,
                decimal: true,
                enabled: !_submitting,
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: WoussonSpacing.sm),
              Wrap(
                spacing: WoussonSpacing.sm,
                children: <Widget>[
                  for (final method in PaymentMethod.values)
                    ChoiceChip(
                      label: Text(method.labelIn(context.l10n)),
                      selected: _method == method,
                      onSelected: _submitting || _paid <= 0
                          ? null
                          : (_) => setState(() => _method = method),
                    ),
                ],
              ),

              if (_storedTotal > 0) ...<Widget>[
                const SizedBox(height: WoussonSpacing.md),
                Text(
                  outstanding <= 0
                      ? context.l10n.finFullyPaid
                      : context.l10n.finStillDue(
                          formatAmountValue(outstanding, currency),
                          currency,
                        ),
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: outstanding <= 0
                        ? WoussonColors.bluePrimary
                        : WoussonColors.redAccent,
                  ),
                ),
              ],
            ],

            const SizedBox(height: WoussonSpacing.md),
            WoussonDateField(
              label: context.l10n.finSaleDate,
              value: _occurredOn,
              enabled: !_submitting,
              onPicked: (d) => setState(() => _occurredOn = d),
            ),

            if (closedMonth) ...<Widget>[
              const SizedBox(height: WoussonSpacing.md),
              WoussonNotification(
                message: context.l10n.finMonthClosedNoEntry(
                  formatMonth(_occurredOn),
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
              label: _isEditing
                  ? context.l10n.prodSaveCorrection
                  : context.l10n.finSaveSale,
              icon: Icons.check,
              expanded: true,
              loading: _submitting,
              onPressed:
                  _submitting || _quantity <= 0 || closedMonth || overEggStock
                  ? null
                  : _submit,
            ),
          ],
        ),
      ),
    );
  }
}

class _Label extends StatelessWidget {
  const _Label({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: Theme.of(
      context,
    ).textTheme.labelSmall?.copyWith(color: WoussonColors.textMuted),
  );
}

/// Les oeufs disponibles a la date de la vente (ADR-046).
///
/// LE STOCK SE DIT AVANT L'ENVOI. La base refuse une vente qui depasse ce
/// qui a ete ramasse ; l'essai du 21 novembre avait pu saisir 5 000
/// alveoles contre 58. Une vente dans une autre unite que l'alveole ou
/// l'oeuf ne se compare pas.
class _EggStockHint extends ConsumerWidget {
  const _EggStockHint({
    required this.farmId,
    required this.day,
    required this.exceeded,
  });

  final String farmId;
  final DateTime day;
  final bool exceeded;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stock = ref
        .watch(eggStockProvider((farmId: farmId, day: DateUtils.dateOnly(day))))
        .value;
    if (stock == null) return const SizedBox.shrink();

    final available = stock < 0 ? 0 : stock;

    return Padding(
      padding: const EdgeInsets.only(bottom: WoussonSpacing.md),
      child: exceeded
          ? WoussonNotification.error(
              message:
                  '${context.l10n.finEggStock(formatTrays(available / 30))} '
                  '${context.l10n.finEggStockExceeded}',
            )
          : Text(
              context.l10n.finEggStock(formatTrays(available / 30)),
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: WoussonColors.textMuted),
            ),
    );
  }
}
