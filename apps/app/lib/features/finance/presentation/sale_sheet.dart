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
import '../domain/amount_entry.dart';
import '../domain/finance.dart';
import '../domain/period_closure.dart';
import 'finance_providers.dart';

/// Enregistrement d'une vente.
///
/// LE CLIENT EST SAISI ICI, pas choisi dans une liste. Il n'y a pas de
/// referentiel clients, et c'est une decision produit : un acheteur de
/// marche ne revient pas forcement, et l'obliger a exister avant la vente
/// ajouterait un ecran au geste le plus frequent du gestionnaire.
///
/// PAYE OU CREDIT N'EST PAS UN INTERRUPTEUR. C'est le montant deja regle
/// qui le decide : zero fait une creance, le total fait une vente payee, et
/// entre les deux un reglement partiel -- le cas le plus frequent sur un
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

  late SaleType _type = widget.existing?.type ?? SaleType.eggs;
  late String _unit = widget.existing?.unit ?? _type.defaultUnit;
  late DateTime _occurredOn = widget.existing?.occurredOn ?? DateTime.now();
  PaymentMethod _method = PaymentMethod.cash;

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
    super.dispose();
  }

  double? _parse(TextEditingController c) =>
      double.tryParse(c.text.trim().replaceAll(' ', '').replaceAll(',', '.'));

  double get _quantity => _parse(_quantityController) ?? 0;
  double get _unitPrice => _parse(_priceController) ?? 0;
  double get _paid => _parse(_paidController) ?? 0;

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
    if (unit == null) return 'Quantité';

    return switch (unit) {
      MeasurementUnit.tray => 'Nombre d’alvéoles',
      MeasurementUnit.hen => 'Nombre de poules',
      MeasurementUnit.bag => 'Nombre de sacs',
      MeasurementUnit.piece => 'Nombre d’unités',
      _ => 'Quantité',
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
      setState(() => _error = 'Indiquez la quantité vendue.');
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

    final repository = ref.read(financeRepositoryProvider);
    final currency = ref.read(workingCurrencyProvider);
    final name = _customerNameController.text.trim();
    final phone = _customerPhoneController.text.trim();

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
        );
      } else {
        final sale = await repository.createSale(
          organizationId: organizationId,
          farmId: widget.farmId,
          type: _type,
          quantity: _quantity,
          unit: _unit,
          unitPrice: _unitPrice,
          currency: currency,
          occurredOn: _occurredOn,
          customerName: name.isEmpty ? null : name,
          customerPhone: phone.isEmpty ? null : phone,
        );

        // Le reglement est facultatif : une vente a credit n'en a pas. Le
        // saisir ici evite au gestionnaire de rouvrir la vente juste apres
        // l'avoir enregistree, pour le cas le plus courant -- payee au
        // comptant.
        if (_paid > 0) {
          await repository.recordPayment(
            organizationId: organizationId,
            saleId: sale.id,
            amount: _paid,
            currency: currency,
            method: _method,
            paidOn: _occurredOn,
          );
        }
      }

      ref
        ..invalidate(salesProvider(widget.farmId))
        ..invalidate(receivablesProvider(widget.farmId))
        ..invalidate(saleBalancesProvider(widget.farmId));

      if (!mounted) return;
      Navigator.of(context).pop();
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _error = describeFailure(
          error,
          action: _isEditing
              ? 'La vente n’a pas pu être corrigée.'
              : 'La vente n’a pas pu être enregistrée.',
        ).message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final currency = ref.watch(workingCurrencyProvider);
    final outstanding = _storedTotal - _paid;

    // LE MOIS CLOS SE DIT AVANT L'ENVOI. Le serveur refusera de toute
    // facon ; le dire ici evite au gestionnaire de saisir une vente
    // entiere pour apprendre ensuite qu'elle n'a nulle part ou aller.
    final closedMonth = ref
        .watch(closureCalendarProvider(widget.farmId))
        .isClosed(_occurredOn);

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
              _isEditing ? 'Corriger la vente' : 'Nouvelle vente',
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: WoussonSpacing.lg),

            _Label(text: 'PRODUIT'),
            const SizedBox(height: WoussonSpacing.sm),
            Wrap(
              spacing: WoussonSpacing.sm,
              runSpacing: WoussonSpacing.sm,
              children: <Widget>[
                for (final type in SaleType.values)
                  ChoiceChip(
                    label: Text(type.label),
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
                    onChanged: (_) =>
                        setState(() => _derive(AmountField.quantity)),
                  ),
                ),
                const SizedBox(width: WoussonSpacing.md),
                Expanded(
                  child: WoussonUnitField(
                    value: _unit,
                    enabled: !_submitting,
                    onChanged: (unit) => setState(() => _unit = unit),
                  ),
                ),
              ],
            ),
            const SizedBox(height: WoussonSpacing.md),

            // TROIS CHAMPS, DEUX SUFFISENT. Prix unitaire et total se
            // deduisent l'un de l'autre des que la quantite est connue.
            Row(
              children: <Widget>[
                Expanded(
                  child: WoussonTextField.number(
                    label: 'Prix unitaire ($currency)',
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
                    label: 'Montant total ($currency)',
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
                    // l'ecart existe -- c'est-a-dire rarement.
                    errorText: _amounts.hasDrift
                        ? 'Sera enregistre '
                              '${(_amounts.storedTotal ?? 0).round()} '
                              '$currency : le prix unitaire déduit est '
                              'arrondi au centième.'
                        : null,
                    onChanged: (_) =>
                        setState(() => _derive(AmountField.total)),
                  ),
                ),
              ],
            ),
            const SizedBox(height: WoussonSpacing.lg),

            _Label(text: 'CLIENT'),
            const SizedBox(height: WoussonSpacing.sm),
            WoussonTextField(
              label: 'Nom',
              helper: 'Facultatif. Une vente au comptant peut rester anonyme.',
              controller: _customerNameController,
              enabled: !_submitting,
            ),
            const SizedBox(height: WoussonSpacing.md),
            WoussonTextField(
              label: 'Téléphone',
              helper: 'Utile pour relancer une créance.',
              controller: _customerPhoneController,
              keyboardType: TextInputType.phone,
              enabled: !_submitting,
            ),
            const SizedBox(height: WoussonSpacing.lg),

            if (!_isEditing) ...<Widget>[
              _Label(text: 'RÈGLEMENT'),
              const SizedBox(height: WoussonSpacing.sm),
              WoussonTextField.number(
                label: 'Montant déjà réglé ($currency)',
                helper: 'Laissez à zéro pour une vente entièrement à crédit.',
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
                      label: Text(method.label),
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
                      ? 'Vente entièrement réglée.'
                      : 'Reste du : ${outstanding.round()} $currency',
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
              label: 'Date de la vente',
              value: _occurredOn,
              enabled: !_submitting,
              onPicked: (d) => setState(() => _occurredOn = d),
            ),

            if (closedMonth) ...<Widget>[
              const SizedBox(height: WoussonSpacing.md),
              WoussonNotification(
                message:
                    '${formatMonth(_occurredOn)} est clôturé : aucune '
                    'écriture n’y entre plus. Choisissez une autre date.',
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
                  ? 'Enregistrer la correction'
                  : 'Enregistrer la vente',
              icon: Icons.check,
              expanded: true,
              loading: _submitting,
              onPressed: _submitting || _quantity <= 0 || closedMonth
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
    style: Theme.of(context).textTheme.labelSmall?.copyWith(
      color: WoussonColors.blueLight,
      letterSpacing: 0.8,
    ),
  );
}
