import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../app/theme/wousson_colors.dart';
import '../../../app/theme/wousson_theme.dart';
import '../../../core/errors/user_message.dart';
import '../../../shared/widgets/wousson_button.dart';
import '../../../shared/widgets/wousson_card.dart';
import '../../../shared/widgets/wousson_date_field.dart';
import '../../../shared/widgets/wousson_notification.dart';
import '../../../shared/widgets/wousson_text_field.dart';
import '../../insights/presentation/metric_widgets.dart' show formatAmount;
import '../domain/finance.dart';
import 'finance_providers.dart';

/// Encaissement d'un reglement sur une vente.
///
/// LE MONTANT N'EST PAS PLAFONNE AU RESTE DU. Un client peut payer d'avance,
/// ou arrondir a la hausse. Refuser le trop-percu obligerait a mentir sur ce
/// qui est reellement entre en caisse -- et la caisse, elle, ne ment pas.
///
/// LA DEVISE EST CELLE DE LA VENTE, et PostgreSQL le verrouille par une cle
/// etrangere : un reglement en euros sur une vente en francs guineens est
/// refuse par la base, pas seulement par l'interface.
class PaymentSheet extends ConsumerStatefulWidget {
  const PaymentSheet({
    required this.sale,
    required this.balance,
    required this.farmId,
    super.key,
  });

  final Sale sale;
  final SaleBalance balance;
  final String farmId;

  @override
  ConsumerState<PaymentSheet> createState() => _PaymentSheetState();
}

class _PaymentSheetState extends ConsumerState<PaymentSheet> {
  late final _amountController = TextEditingController(
    // Pre-rempli avec le reste du : c'est le cas le plus frequent, et un
    // champ vide obligerait a retaper un montant deja affiche juste au-dessus.
    text: widget.balance.outstanding.round().toString(),
  );
  final _referenceController = TextEditingController();

  PaymentMethod _method = PaymentMethod.cash;
  DateTime _paidOn = DateTime.now();
  bool _submitting = false;
  String? _error;

  @override
  void dispose() {
    _amountController.dispose();
    _referenceController.dispose();
    super.dispose();
  }

  double get _amount =>
      double.tryParse(
        _amountController.text.trim().replaceAll(' ', '').replaceAll(',', '.'),
      ) ??
      0;

  Future<void> _submit() async {
    if (_amount <= 0) {
      setState(() => _error = 'Indiquez le montant regle.');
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

    try {
      final reference = _referenceController.text.trim();

      await ref
          .read(financeRepositoryProvider)
          .recordPayment(
            organizationId: organizationId,
            saleId: widget.sale.id,
            amount: _amount,
            currency: widget.sale.currency,
            method: _method,
            paidOn: _paidOn,
            externalReference: reference.isEmpty ? null : reference,
          );

      ref
        ..invalidate(receivablesProvider(widget.farmId))
        ..invalidate(saleBalancesProvider(widget.farmId))
        ..invalidate(paymentsProvider(widget.sale.id));

      if (!mounted) return;
      Navigator.of(context).pop();
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _error = describeFailure(
          error,
          action: 'Le reglement n a pas pu etre enregistre.',
        ).message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final currency = widget.sale.currency;
    final remaining = widget.balance.outstanding - _amount;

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
              'Enregistrer un reglement',
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: WoussonSpacing.lg),

            WoussonCard(
              title: widget.balance.customerName ?? 'Client non renseigne',
              subtitle:
                  'Vente du ${_shortDate(widget.sale.occurredOn)}, '
                  '${formatAmount(widget.balance.totalAmount, currency)}',
              child: Row(
                children: <Widget>[
                  Text(
                    'Reste du',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: WoussonColors.blueLight,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    formatAmount(widget.balance.outstanding, currency),
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: WoussonColors.redAccent,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: WoussonSpacing.lg),

            WoussonTextField.number(
              label: 'Montant regle ($currency)',
              controller: _amountController,
              decimal: true,
              enabled: !_submitting,
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: WoussonSpacing.md),

            Wrap(
              spacing: WoussonSpacing.sm,
              runSpacing: WoussonSpacing.sm,
              children: <Widget>[
                for (final method in PaymentMethod.values)
                  ChoiceChip(
                    label: Text(method.label),
                    selected: _method == method,
                    onSelected: _submitting
                        ? null
                        : (_) => setState(() => _method = method),
                  ),
              ],
            ),
            const SizedBox(height: WoussonSpacing.md),

            WoussonTextField(
              label: 'Reference',
              helper:
                  'Numero de transaction mobile money, bordereau. '
                  'C est ce qui permet de retrouver un reglement conteste.',
              controller: _referenceController,
              enabled: !_submitting,
            ),
            const SizedBox(height: WoussonSpacing.md),

            WoussonDateField(
              label: 'Date du reglement',
              value: _paidOn,
              enabled: !_submitting,
              earliest: financeEarliestDay(),
              onPicked: (d) => setState(() => _paidOn = d),
            ),

            if (_amount > 0) ...<Widget>[
              const SizedBox(height: WoussonSpacing.md),
              Text(
                remaining <= 0
                    ? 'La vente sera entierement reglee.'
                    : 'Il restera ${formatAmount(remaining, currency)}.',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: remaining <= 0
                      ? WoussonColors.bluePrimary
                      : WoussonColors.blueLight,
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
              label: 'Enregistrer le reglement',
              icon: Icons.check,
              expanded: true,
              loading: _submitting,
              onPressed: _submitting || _amount <= 0 ? null : _submit,
            ),
          ],
        ),
      ),
    );
  }

  static String _shortDate(DateTime date) =>
      '${date.day.toString().padLeft(2, '0')}/'
      '${date.month.toString().padLeft(2, '0')}/${date.year}';
}
