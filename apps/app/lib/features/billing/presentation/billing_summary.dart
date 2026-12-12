import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/wousson_theme.dart';
import '../../../core/i18n/l10n.dart';
import '../../../shared/widgets/wousson_button.dart';
import '../../../shared/widgets/wousson_error_state.dart';
import '../../../shared/widgets/wousson_loader.dart';
import 'billing_providers.dart';
import 'manage_subscription_button.dart';
import 'subscription_status_card.dart';

/// L'abonnement en un coup d'œil : état, validité, une seule action, et
/// l'historique.
///
/// RÉGLER OU GÉRER, JAMAIS LES DEUX. Tant que rien n'est réglé en ligne, le
/// bouton mène au paiement ; ensuite, au portail du fournisseur. Un accès
/// offert n'a ni l'un ni l'autre.
class BillingSummary extends ConsumerWidget {
  const BillingSummary({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final etat = ref.watch(subscriptionStateProvider);

    if (etat.isLoading && !etat.hasValue) {
      return WoussonLoader(message: context.l10n.billLoading);
    }
    if (etat.hasError && !etat.hasValue) {
      return WoussonErrorState(
        title: context.l10n.billUnavailableTitle,
        description: context.l10n.billUnavailableDescription,
        details: '${etat.error}',
        onRetry: () => ref.invalidate(subscriptionStateProvider),
      );
    }

    final abonnement = etat.value;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        SubscriptionStatusCard(state: abonnement),
        const SizedBox(height: WoussonSpacing.lg),
        if (abonnement != null && abonnement.exempt)
          const SizedBox.shrink()
        else if (abonnement != null && abonnement.managedOnline)
          const ManageSubscriptionButton()
        else
          WoussonButton.primary(
            label: context.l10n.billingPay,
            icon: Icons.credit_card_outlined,
            expanded: true,
            onPressed: () => context.go('/subscription'),
          ),
        const SizedBox(height: WoussonSpacing.sm),
        WoussonButton.secondary(
          label: context.l10n.billSeeHistory,
          icon: Icons.receipt_long_outlined,
          expanded: true,
          onPressed: () => context.go('/subscription/history'),
        ),
      ],
    );
  }
}
