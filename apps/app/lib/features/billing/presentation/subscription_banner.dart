import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/providers.dart';
import '../../../app/theme/wousson_theme.dart';
import '../../../core/i18n/l10n.dart';
import '../../../core/links/publisher_contact.dart';
import '../../../core/permissions/permissions.dart';
import '../../../shared/widgets/wousson_button.dart';
import '../../../shared/widgets/wousson_notification.dart';
import 'billing_providers.dart';

/// Fin d'essai et abonnement echu, dits au-dessus de chaque ecran (ADR-023).
///
/// POUR L'AFFICHAGE SEULEMENT. C'est `app.organization_write_locked` qui
/// refuse l'ecriture ; ce bandeau evite seulement de l'apprendre au moment
/// ou une saisie echoue.
///
/// LE RESPONSABLE REGLE, LES AUTRES PREVIENNENT. En ligne depuis l'ecran
/// d'abonnement, ou a la main : WhatsApp ou un appel.
class SubscriptionBanner extends ConsumerWidget {
  const SubscriptionBanner({super.key});

  /// A partir de combien de jours restants l'essai s'annonce.
  static const int warnWithinDays = 3;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final access = ref.watch(accessProvider);
    if (!access.scope.isActiveMember) return const SizedBox.shrink();

    final state = ref.watch(subscriptionStateProvider).value;
    if (state == null || state.exempt) return const SizedBox.shrink();

    final l = context.l10n;
    final canPay = access.can(Permissions.billingPay);
    // Regler en ligne n'a de sens que si un moyen de paiement est propose.
    final online =
        canPay &&
        (ref.watch(paymentMethodsProvider).value?.isNotEmpty ?? false);
    final trial = state.status == 'trialing';

    if (state.isLocked) {
      return _Frame(
        child: WoussonNotification(
          tone: WoussonNotificationTone.warning,
          title: trial ? l.subBannerTrialOverTitle : l.subBannerLapsedTitle,
          message: online
              ? l.subBannerLockedPayOnline
              : canPay
              ? l.subBannerLockedPay
              : l.subBannerLockedTellManager,
          action: canPay ? const _ContactActions() : null,
        ),
      );
    }

    // UN IMPAYE PREVIENT AVANT DE SUSPENDRE (ADR-038) : la date dite ici
    // est celle ou le declencheur commencera a refuser.
    final grace = state.graceEnd;
    if (grace != null) {
      final date = MaterialLocalizations.of(context).formatShortDate(grace);
      return _Frame(
        child: WoussonNotification(
          tone: WoussonNotificationTone.warning,
          title: l.subBannerPastDueTitle,
          message: canPay
              ? l.subBannerGracePay(date)
              : l.subBannerGraceTellManager(date),
          action: canPay
              ? WoussonButton.secondary(
                  label: l.subBannerSeeSubscription,
                  onPressed: () => context.go(kSubscriptionLocation),
                )
              : null,
        ),
      );
    }

    final end = state.currentPeriodEnd;
    if (!trial || end == null) return const SizedBox.shrink();

    final days = end.difference(DateTime.now()).inHours / 24;
    if (days > warnWithinDays) return const SizedBox.shrink();

    return _Frame(
      child: WoussonNotification(
        tone: WoussonNotificationTone.info,
        message: days <= 1
            ? l.subBannerTrialLastDay
            : l.subBannerTrialDaysLeft(days.ceil()),
        action: canPay
            ? WoussonButton.secondary(
                label: l.subBannerSeeSubscription,
                onPressed: () => context.go(kSubscriptionLocation),
              )
            : null,
      ),
    );
  }
}

class _Frame extends StatelessWidget {
  const _Frame({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(
      WoussonSpacing.md,
      WoussonSpacing.sm,
      WoussonSpacing.md,
      0,
    ),
    child: child,
  );
}

/// Regler en ligne d'abord ; WhatsApp et appel restent en secours.
class _ContactActions extends StatelessWidget {
  const _ContactActions();

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return Wrap(
      spacing: WoussonSpacing.sm,
      runSpacing: WoussonSpacing.sm,
      children: <Widget>[
        WoussonButton.primary(
          label: l.subBannerSeeSubscription,
          icon: Icons.credit_card_outlined,
          onPressed: () => context.go(kSubscriptionLocation),
        ),
        WoussonButton.secondary(
          label: l.subBannerWhatsapp,
          icon: Icons.chat_outlined,
          onPressed: () => PublisherContact.open(
            PublisherContact.whatsapp(l.subBannerWhatsappMessage),
          ),
        ),
        WoussonButton.secondary(
          label: l.subBannerCall,
          icon: Icons.call_outlined,
          onPressed: () => PublisherContact.open(PublisherContact.call()),
        ),
      ],
    );
  }
}
