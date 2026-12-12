import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../app/theme/wousson_theme.dart';
import '../../../core/i18n/l10n.dart';
import '../../../shared/widgets/wousson_badge.dart';
import '../../../shared/widgets/wousson_card.dart';
import '../../../shared/widgets/wousson_empty_state.dart';
import '../../../shared/widgets/wousson_error_state.dart';
import '../../../shared/widgets/wousson_loader.dart';
import '../../insights/presentation/metric_widgets.dart' show formatAmount;
import '../domain/billing.dart';
import 'billing_providers.dart';
import 'subscription_status_card.dart';

/// Les règlements de l'abonnement, du plus récent au plus ancien.
class SubscriptionHistoryScreen extends ConsumerWidget {
  const SubscriptionHistoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final paiements = ref.watch(subscriptionPaymentsProvider);

    if (paiements.isLoading && !paiements.hasValue) {
      return WoussonLoader(message: context.l10n.billLoading);
    }
    if (paiements.hasError && !paiements.hasValue) {
      return WoussonErrorState(
        title: context.l10n.billUnavailableTitle,
        description: context.l10n.billUnavailableDescription,
        details: '${paiements.error}',
        onRetry: () => ref.invalidate(subscriptionPaymentsProvider),
      );
    }

    // SEULS LES REGLEMENTS ABOUTIS OU REFUSES : une intention en attente est
    // interne, elle ne se montre pas.
    final liste = (paiements.value ?? <SubscriptionPayment>[])
        .where((p) => p.isSettledOrDeclined)
        .toList(growable: false);

    return RefreshIndicator(
      onRefresh: () => ref.refresh(subscriptionPaymentsProvider.future),
      child: ListView(
        padding: const EdgeInsets.all(WoussonSpacing.lg),
        children: <Widget>[
          if (liste.isEmpty)
            WoussonEmptyState(
              icon: Icons.receipt_long_outlined,
              title: context.l10n.billHistoryEmptyTitle,
              description: context.l10n.billHistoryEmptyBody,
            )
          else
            for (final paiement in liste)
              Padding(
                padding: const EdgeInsets.only(bottom: WoussonSpacing.sm),
                child: _Reglement(paiement: paiement),
              ),
        ],
      ),
    );
  }
}

class _Reglement extends StatelessWidget {
  const _Reglement({required this.paiement});

  final SubscriptionPayment paiement;

  @override
  Widget build(BuildContext context) {
    final facture = paiement.invoiceUrl;
    return WoussonCard(
      title: formatAmount(paiement.amount, paiement.currency),
      subtitle: context.l10n.billPaymentLine(
        formatDay(paiement.createdAt),
        paiement.billingInterval == BillingInterval.year.wireName
            ? context.l10n.billFormulaYearly
            : context.l10n.billFormulaMonthly,
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (facture != null) ...<Widget>[
            TextButton.icon(
              icon: const Icon(Icons.receipt_long_outlined),
              label: Text(context.l10n.billInvoice),
              onPressed: () => launchUrl(
                Uri.parse(facture),
                mode: LaunchMode.externalApplication,
              ),
            ),
            const SizedBox(width: WoussonSpacing.sm),
          ],
          WoussonBadge(
            label: paiement.status.labelIn(context.l10n),
            tone: paiement.status == PaymentStatus.succeeded
                ? WoussonBadgeTone.positive
                : WoussonBadgeTone.critical,
          ),
        ],
      ),
      child: const SizedBox.shrink(),
    );
  }
}
