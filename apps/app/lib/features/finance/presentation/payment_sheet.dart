import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../app/theme/wousson_colors.dart';
import '../../../app/theme/wousson_theme.dart';
import '../../../core/errors/user_message.dart';
import '../../../core/i18n/l10n.dart';
import '../../../core/money/currency.dart';
import '../../../shared/widgets/wousson_button.dart';
import '../../../shared/widgets/wousson_card.dart';
import '../../../shared/widgets/wousson_date_field.dart';
import '../../../shared/widgets/wousson_notification.dart';
import '../../../shared/widgets/wousson_text_field.dart';
import '../../documents/domain/business_document.dart';
import '../../documents/domain/document_assembly.dart';
import '../../documents/presentation/document_action.dart';
import '../../insights/presentation/metric_widgets.dart' show formatAmount;
import '../../notifications/presentation/notifications_providers.dart';
import '../domain/finance.dart';
import 'finance_providers.dart';

/// Encaissement d'un reglement sur une vente.
///
/// LE MONTANT N'EST PAS PLAFONNE AU RESTE DU. Un client peut payer d'avance,
/// ou arrondir a la hausse. Refuser le trop-percu obligerait a mentir sur ce
/// qui est reellement entre en caisse, et la caisse, elle, ne ment pas.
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
    text: amountInputText(widget.balance.outstanding, widget.balance.currency),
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
      setState(() => _error = context.l10n.finPayEnterAmount);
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
        ..invalidate(paymentsProvider(widget.sale.id))
        // Une creance reglee perd son alerte de retard.
        ..invalidate(notificationsProvider);

      if (!mounted) return;
      Navigator.of(context).pop();
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _error = describeFailure(
          error,
          action: context.l10n.finPaySaveFailedAction,
        ).message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final currency = widget.sale.currency;
    final remaining = widget.balance.outstanding - _amount;
    final settled = widget.balance.isSettled;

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
              settled
                  ? context.l10n.finPaymentsOfSale
                  : context.l10n.finRecordPayment,
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: WoussonSpacing.lg),

            WoussonCard(
              title:
                  widget.balance.customerName ??
                  context.l10n.finCustomerUnknown,
              subtitle: context.l10n.finSaleOf(
                _shortDate(widget.sale.occurredOn),
                formatAmount(widget.balance.totalAmount, currency),
              ),
              child: Row(
                children: <Widget>[
                  Text(
                    settled
                        ? context.l10n.finSaleSettled
                        : context.l10n.finAmountDue,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: WoussonColors.textMuted,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    formatAmount(widget.balance.outstanding, currency),
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: settled
                          ? WoussonColors.bluePrimary
                          : WoussonColors.redAccent,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: WoussonSpacing.lg),

            _Receipts(sale: widget.sale, farmId: widget.farmId),

            if (settled)
              // RIEN A ENCAISSER, DONC PAS DE FORMULAIRE. Le laisser
              // ouvert inviterait a un reglement que le serveur refuserait
              // `payments_within_sale_total` interdit de depasser le
              // total de la vente.
              const SizedBox.shrink()
            else ...<Widget>[
              WoussonTextField.number(
                label: context.l10n.finAmountPaid(currency),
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
                      label: Text(method.labelIn(context.l10n)),
                      selected: _method == method,
                      onSelected: _submitting
                          ? null
                          : (_) => setState(() => _method = method),
                    ),
                ],
              ),
              const SizedBox(height: WoussonSpacing.md),

              WoussonTextField(
                label: context.l10n.finReference,
                helper: context.l10n.finReferenceHelper,
                controller: _referenceController,
                enabled: !_submitting,
              ),
              const SizedBox(height: WoussonSpacing.md),

              WoussonDateField(
                label: context.l10n.finPaymentDate,
                value: _paidOn,
                enabled: !_submitting,
                onPicked: (d) => setState(() => _paidOn = d),
              ),

              if (_amount > 0) ...<Widget>[
                const SizedBox(height: WoussonSpacing.md),
                Text(
                  remaining <= 0
                      ? context.l10n.finWillBeSettled
                      : context.l10n.finWillRemain(
                          formatAmount(remaining, currency),
                        ),
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: remaining <= 0
                        ? WoussonColors.bluePrimary
                        : WoussonColors.textMuted,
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
                label: context.l10n.finSavePayment,
                icon: Icons.check,
                expanded: true,
                loading: _submitting,
                onPressed: _submitting || _amount <= 0 ? null : _submit,
              ),
            ],
          ],
        ),
      ),
    );
  }

  static String _shortDate(DateTime date) =>
      '${date.day.toString().padLeft(2, '0')}/'
      '${date.month.toString().padLeft(2, '0')}/${date.year}';
}

/// Les reglements deja enregistres, chacun avec son recu.
///
/// C'EST ICI QUE LE RECU SE RETROUVE. Un client revient trois semaines plus
/// tard en contestant avoir paye : le gestionnaire ouvre la vente, voit la
/// ligne, et reimprime la piece qui porte le numero, la date et le mode de
/// reglement. Sans cet ecran, le recu n'existait qu'a l'instant du paiement.
class _Receipts extends ConsumerWidget {
  const _Receipts({required this.sale, required this.farmId});

  final Sale sale;
  final String farmId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final payments = ref.watch(paymentsProvider(sale.id)).value;
    if (payments == null || payments.isEmpty) return const SizedBox.shrink();

    final theme = Theme.of(context);
    final confirmed = payments
        .where((p) => p.status == FinancialStatus.confirmed)
        .toList(growable: false);
    if (confirmed.isEmpty) return const SizedBox.shrink();

    // Reste du apres chaque reglement, dans l'ordre ou ils sont tombes. Le
    // recu doit dire ce qu'il restait CE JOUR-LA, pas aujourd'hui.
    final chronological = <Payment>[...confirmed]
      ..sort((a, b) => a.paidOn.compareTo(b.paidOn));
    var running = sale.totalAmount;
    final outstandingAfter = <String, double>{};
    for (final payment in chronological) {
      running -= payment.amount;
      outstandingAfter[payment.id] = running;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(
          context.l10n.finPayments,
          style: theme.textTheme.labelSmall?.copyWith(
            color: WoussonColors.textMuted,
          ),
        ),
        const SizedBox(height: WoussonSpacing.xs),
        for (final payment in chronological.reversed)
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  '${_shortDay(payment.paidOn)}, ${payment.method.labelIn(context.l10n)}'
                  '${payment.receiptNumber == null ? '' : '\n${payment.receiptNumber}'}',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: WoussonColors.textMuted,
                  ),
                ),
              ),
              Text(
                formatAmount(payment.amount, payment.currency),
                style: theme.textTheme.bodyMedium,
              ),
              if (payment.receiptNumber != null)
                DocumentAction(
                  farmId: farmId,
                  compact: true,
                  kind: DocumentKind.receipt,
                  compose: (issuer, farmName) => receiptFor(
                    payment: payment,
                    sale: sale,
                    issuer: issuer,
                    farmName: farmName,
                    outstandingAfter: outstandingAfter[payment.id],
                  ),
                )
              else
                const SizedBox(width: WoussonTheme.minimumTouchTarget),
            ],
          ),
        const SizedBox(height: WoussonSpacing.lg),
      ],
    );
  }

  static String _shortDay(DateTime date) =>
      '${date.day.toString().padLeft(2, '0')}/'
      '${date.month.toString().padLeft(2, '0')}';
}
