import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../app/theme/wousson_colors.dart';
import '../../../app/theme/wousson_theme.dart';
import '../../../shared/widgets/wousson_button.dart';
import '../../../shared/widgets/wousson_card.dart';
import '../../../shared/widgets/wousson_notification.dart';
import '../../../shared/widgets/wousson_text_field.dart';
import '../domain/finance.dart';
import 'expense_sheet.dart' show FinanceDateField;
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
class SaleSheet extends ConsumerStatefulWidget {
  const SaleSheet({required this.farmId, super.key});

  final String farmId;

  @override
  ConsumerState<SaleSheet> createState() => _SaleSheetState();
}

class _SaleSheetState extends ConsumerState<SaleSheet> {
  final _quantityController = TextEditingController();
  final _priceController = TextEditingController();
  final _customerNameController = TextEditingController();
  final _customerPhoneController = TextEditingController();
  final _paidController = TextEditingController();

  SaleType _type = SaleType.eggs;
  late String _unit = _type.defaultUnit;
  DateTime _occurredOn = DateTime.now();
  PaymentMethod _method = PaymentMethod.cash;

  bool _submitting = false;
  String? _error;

  @override
  void dispose() {
    _quantityController.dispose();
    _priceController.dispose();
    _customerNameController.dispose();
    _customerPhoneController.dispose();
    _paidController.dispose();
    super.dispose();
  }

  double? _parse(TextEditingController c) =>
      double.tryParse(c.text.trim().replaceAll(' ', '').replaceAll(',', '.'));

  double get _quantity => _parse(_quantityController) ?? 0;
  double get _unitPrice => _parse(_priceController) ?? 0;
  double get _total => _quantity * _unitPrice;
  double get _paid => _parse(_paidController) ?? 0;

  Future<void> _submit() async {
    if (_quantity <= 0) {
      setState(() => _error = 'Indiquez la quantite vendue.');
      return;
    }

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

    final repository = ref.read(financeRepositoryProvider);
    final currency = ref.read(workingCurrencyProvider);
    final name = _customerNameController.text.trim();
    final phone = _customerPhoneController.text.trim();

    try {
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
        _error = 'La vente n a pas pu etre enregistree. $error';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final currency = ref.watch(workingCurrencyProvider);
    final outstanding = _total - _paid;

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
            Text('Nouvelle vente', style: theme.textTheme.titleMedium),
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
                            // L'unite suit le produit : l'oeuf se vend a
                            // l'alveole, la poule a la piece. La laisser
                            // inchangee produirait « 12 alveoles de poules ».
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
                    label: 'Quantite ($_unit)',
                    controller: _quantityController,
                    decimal: true,
                    enabled: !_submitting,
                    onChanged: (_) => setState(() {}),
                  ),
                ),
                const SizedBox(width: WoussonSpacing.md),
                Expanded(
                  child: WoussonTextField.number(
                    label: 'Prix unitaire',
                    controller: _priceController,
                    decimal: true,
                    enabled: !_submitting,
                    onChanged: (_) => setState(() {}),
                  ),
                ),
              ],
            ),
            const SizedBox(height: WoussonSpacing.md),

            WoussonCard(
              child: Row(
                children: <Widget>[
                  Text(
                    'Total',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: WoussonColors.blueLight,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    '${_total.round()} $currency',
                    style: theme.textTheme.headlineSmall?.copyWith(
                      color: WoussonColors.bluePrimary,
                    ),
                  ),
                ],
              ),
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
              label: 'Telephone',
              helper: 'Utile pour relancer une creance.',
              controller: _customerPhoneController,
              keyboardType: TextInputType.phone,
              enabled: !_submitting,
            ),
            const SizedBox(height: WoussonSpacing.lg),

            _Label(text: 'REGLEMENT'),
            const SizedBox(height: WoussonSpacing.sm),
            WoussonTextField.number(
              label: 'Montant deja regle ($currency)',
              helper: 'Laissez a zero pour une vente entierement a credit.',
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

            if (_total > 0) ...<Widget>[
              const SizedBox(height: WoussonSpacing.md),
              Text(
                outstanding <= 0
                    ? 'Vente entierement reglee.'
                    : 'Reste du : ${outstanding.round()} $currency',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: outstanding <= 0
                      ? WoussonColors.bluePrimary
                      : WoussonColors.redAccent,
                ),
              ),
            ],

            const SizedBox(height: WoussonSpacing.md),
            FinanceDateField(
              label: 'Date de la vente',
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
              label: 'Enregistrer la vente',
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
