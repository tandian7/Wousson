import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../app/providers.dart' show workingCurrencyProvider;
import '../../../app/shell/navigation_layout.dart' show NavLabel, SiteEntry;
import '../../../app/theme/wousson_colors.dart';
import '../../../app/theme/wousson_theme.dart';
import '../../../core/errors/user_message.dart';
import '../../../core/i18n/l10n.dart';
import '../../../core/links/public_site.dart';
import '../../../shared/widgets/wousson_badge.dart';
import '../../../shared/widgets/wousson_button.dart';
import '../../../shared/widgets/wousson_card.dart';
import '../../../shared/widgets/wousson_error_state.dart';
import '../../../shared/widgets/wousson_loader.dart';
import '../../../shared/widgets/wousson_notification.dart';
import '../../../shared/widgets/wousson_site_link.dart';
import '../../insights/presentation/metric_widgets.dart' show formatAmount;
import '../domain/billing.dart';
import 'billing_providers.dart';
import 'checkout_controller.dart';

/// L'abonnement, vu par le responsable qui le paie.
///
/// A NE PAS CONFONDRE AVEC `/subscriptions`, la console de l'equipe
/// Wousson qui liste les abonnements de tous les clients. Deux publics,
/// deux perimetres, deux ecrans.
///
/// L'INTERFACE NE CONNAIT AUCUN FOURNISSEUR. Elle affiche les lignes de
/// `payment_providers` telles quelles ; un quatrieme rail apparait ici
/// sans qu'une ligne de ce fichier change (ADR-019).
///
/// ELLE N'OUVRE AUCUN DROIT. Ce qui est affiche sert a lire : c'est un
/// webhook signe qui prolonge la periode, et le declencheur PostgreSQL qui
/// decide de ce qui peut s'ecrire.
///
/// LA CARTE NE SE SAISIT JAMAIS DANS L'APPLICATION (ADR-054). Sur le Web, la
/// page du fournisseur s'ouvre en superposition ; sur Android et iOS, le
/// bouton ouvre le navigateur du systeme.
///
/// LA LOGIQUE VIT DANS `CheckoutController`. Cet ecran ne dit « confirme »
/// que lorsque le serveur l'a dit.
class SubscriptionScreen extends ConsumerStatefulWidget {
  const SubscriptionScreen({super.key});

  @override
  ConsumerState<SubscriptionScreen> createState() => _SubscriptionScreenState();
}

class _SubscriptionScreenState extends ConsumerState<SubscriptionScreen> {
  BillingInterval _interval = BillingInterval.month;

  bool _portailEnCours = false;

  Future<void> _gerer() async {
    setState(() => _portailEnCours = true);
    try {
      final url = await ref.read(billingRepositoryProvider).portalUrl();
      await launchUrl(url, webOnlyWindowName: '_self');
    } on Object catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            describeFailure(
              error,
              action: context.l10n.billPortalFailedAction,
            ).message,
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _portailEnCours = false);
    }
  }

  Future<void> _payer(String provider) {
    return ref
        .read(checkoutControllerProvider.notifier)
        .start(
          provider: provider,
          interval: _interval,
          locale: Localizations.localeOf(context).languageCode,
        );
  }

  @override
  Widget build(BuildContext context) {
    final etat = ref.watch(subscriptionStateProvider);
    final methodes = ref.watch(paymentMethodsProvider);
    final offre = ref.watch(planOfferProvider);
    final paiement = ref.watch(checkoutControllerProvider);

    if (etat.isLoading || methodes.isLoading || offre.isLoading) {
      return WoussonLoader(message: context.l10n.billLoading);
    }

    final erreur = etat.error ?? methodes.error ?? offre.error;
    if (erreur != null) {
      return WoussonErrorState(
        title: context.l10n.billUnavailableTitle,
        description: context.l10n.billUnavailableDescription,
        details: '$erreur',
        onRetry: () => ref
          ..invalidate(subscriptionStateProvider)
          ..invalidate(paymentMethodsProvider)
          ..invalidate(planOfferProvider),
      );
    }

    final moyens = methodes.value ?? <PaymentMethodOption>[];
    final devise = ref.watch(workingCurrencyProvider);
    final abonnement = etat.value;

    // Un abonnement pilote en cours se gere dans le portail : un second
    // Checkout serait refuse par la base.
    // Un essai ne se gere jamais chez le fournisseur : on peut y payer.
    final pilote =
        abonnement != null &&
        abonnement.managedByProvider &&
        (abonnement.status == 'active' || abonnement.status == 'past_due');

    return RefreshIndicator(
      onRefresh: () async {
        ref
          ..invalidate(subscriptionStateProvider)
          ..invalidate(subscriptionPaymentsProvider)
          ..invalidate(paymentMethodsProvider)
          ..invalidate(planOfferProvider);
        await ref.read(subscriptionStateProvider.future);
      },
      child: ListView(
        padding: const EdgeInsets.all(WoussonSpacing.lg),
        children: <Widget>[
          _EtatCard(state: etat.value),
          const SizedBox(height: WoussonSpacing.lg),

          if (paiement.phase != CheckoutPhase.idle &&
              paiement.phase != CheckoutPhase.preparing &&
              paiement.phase != CheckoutPhase.paying) ...<Widget>[
            _PaiementCard(state: paiement),
            const SizedBox(height: WoussonSpacing.lg),
          ],

          if (abonnement != null && abonnement.exempt)
            const SizedBox.shrink()
          else if (pilote)
            WoussonCard(
              title: context.l10n.billManage,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(context.l10n.billManageHint),
                  const SizedBox(height: WoussonSpacing.md),
                  WoussonButton.primary(
                    label: context.l10n.billManage,
                    icon: Icons.open_in_new,
                    loading: _portailEnCours,
                    onPressed: _portailEnCours ? null : _gerer,
                  ),
                ],
              ),
            )
          else
            ..._paiement(context, moyens, offre.value, devise, paiement),

          const SizedBox(height: WoussonSpacing.lg),
          const _HistoriqueSection(),
        ],
      ),
    );
  }

  List<Widget> _paiement(
    BuildContext context,
    List<PaymentMethodOption> moyens,
    PlanOffer? offre,
    String devise,
    CheckoutState paiement,
  ) {
    final annuelPublie = (offre?.prices ?? <PlanPrice>[]).any(
      (p) => p.billingInterval == BillingInterval.year.wireName,
    );

    final unique = moyens.length == 1;

    return <Widget>[
      if (moyens.isEmpty)
        const _ReglementParContact()
      else ...<Widget>[
        if (annuelPublie) ...<Widget>[
          Text(
            context.l10n.billIntervalTitle,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: WoussonSpacing.sm),
          SegmentedButton<BillingInterval>(
            showSelectedIcon: false,
            segments: <ButtonSegment<BillingInterval>>[
              ButtonSegment<BillingInterval>(
                value: BillingInterval.month,
                label: Text(context.l10n.billIntervalMonth),
              ),
              ButtonSegment<BillingInterval>(
                value: BillingInterval.year,
                label: Text(context.l10n.billIntervalYear),
              ),
            ],
            selected: <BillingInterval>{_interval},
            onSelectionChanged: paiement.busy
                ? null
                : (choix) => setState(() => _interval = choix.first),
          ),
          const SizedBox(height: WoussonSpacing.md),
        ],
        // UN SEUL MOYEN : RIEN A CHOISIR, un bouton suffit.
        if (!unique) ...<Widget>[
          Text(
            context.l10n.billChooseMethod,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: WoussonSpacing.sm),
        ],
        if (!kIsWeb) ...<Widget>[
          Text(context.l10n.billMobileBrowserHint),
          const SizedBox(height: WoussonSpacing.sm),
        ],
      ],

      for (final methode in moyens)
        Padding(
          padding: const EdgeInsets.only(bottom: WoussonSpacing.sm),
          child: _BoutonMoyen(
            methode: methode,
            unique: unique,
            // LE PRIX SUR LE BOUTON, ET NON APRES LA REDIRECTION.
            // Personne ne doit decouvrir le montant sur la page du
            // fournisseur.
            prix: offre?.priceFor(
              methode,
              preferredCurrency: devise,
              interval: _interval,
            ),
            enCours:
                paiement.phase == CheckoutPhase.preparing ||
                paiement.phase == CheckoutPhase.paying,
            onPressed: paiement.busy ? null : () => _payer(methode.code),
          ),
        ),
    ];
  }
}

/// Ou en est le paiement qui vient d'etre lance, tel que le serveur le dit.
class _PaiementCard extends ConsumerWidget {
  const _PaiementCard({required this.state});

  final CheckoutState state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final controller = ref.read(checkoutControllerProvider.notifier);

    final (String titre, String corps, bool charge) = switch (state.phase) {
      CheckoutPhase.confirmed => (
        l10n.billConfirmedTitle,
        l10n.billConfirmedBody,
        false,
      ),
      CheckoutPhase.offline => (
        l10n.billOfflineTitle,
        state.problem == CheckoutProblem.prepare && state.message != null
            ? state.message!
            : l10n.billOfflineBody,
        false,
      ),
      CheckoutPhase.failed => (
        l10n.billPayTitle,
        switch (state.problem) {
          CheckoutProblem.overlayUnavailable => l10n.billOverlayUnavailable,
          CheckoutProblem.openFailed => l10n.billOpenFailed,
          CheckoutProblem.declined => l10n.billDeclined,
          _ => state.message ?? l10n.billPrepareFailed,
        },
        false,
      ),
      _ => (
        l10n.billConfirmingTitle,
        state.waitedLong ? l10n.billConfirmingLong : l10n.billConfirmingBody,
        state.phase == CheckoutPhase.confirming && !state.waitedLong,
      ),
    };

    return WoussonCard(
      title: titre,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(corps),
          if (charge) ...<Widget>[
            const SizedBox(height: WoussonSpacing.sm),
            const LinearProgressIndicator(),
          ],
          if (state.reference != null &&
              (state.phase == CheckoutPhase.offline ||
                  (state.phase == CheckoutPhase.confirming &&
                      state.waitedLong))) ...<Widget>[
            const SizedBox(height: WoussonSpacing.md),
            WoussonButton.secondary(
              label: l10n.billCheckAgain,
              icon: Icons.refresh,
              onPressed: controller.recheck,
            ),
          ],
          if (state.phase == CheckoutPhase.confirmed ||
              state.phase == CheckoutPhase.failed) ...<Widget>[
            const SizedBox(height: WoussonSpacing.md),
            WoussonButton.secondary(
              label: l10n.billDismiss,
              icon: Icons.close,
              onPressed: controller.dismiss,
            ),
          ],
        ],
      ),
    );
  }
}

/// Aucun moyen de paiement n'est propose : le reglement passe par l'equipe.
///
/// UNE LISTE VIDE NE DIT RIEN. Le responsable venu payer doit repartir en
/// sachant a qui s'adresser, pas en croyant que l'ecran n'a pas charge.
class _ReglementParContact extends StatelessWidget {
  const _ReglementParContact();

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        WoussonCard(
          title: context.l10n.billPayTitle,
          child: Text(context.l10n.billOnlineClosed),
        ),
        SizedBox(height: WoussonSpacing.sm),
        WoussonSiteLinkGroup(
          entries: <SiteEntry>[
            SiteEntry(
              page: PublicSitePage.contact,
              label: NavLabel.contactWousson,
              icon: Icons.mail_outline,
            ),
          ],
        ),
      ],
    );
  }
}

/// L'icone suit `kind`, une colonne d'affichage. AUCUNE REGLE NE S'Y APPUIE :
/// une valeur inconnue prend l'icone neutre, elle ne casse rien.
IconData _icone(String kind) => switch (kind) {
  'card' => Icons.credit_card_outlined,
  'wallet' => Icons.account_balance_wallet_outlined,
  'offline' => Icons.receipt_long_outlined,
  _ => Icons.smartphone_outlined,
};

/// Un moyen de paiement, avec ce qu'il coute.
class _BoutonMoyen extends StatelessWidget {
  const _BoutonMoyen({
    required this.methode,
    required this.unique,
    required this.prix,
    required this.enCours,
    required this.onPressed,
  });

  final PaymentMethodOption methode;

  /// Seul moyen propose : le bouton ne nomme pas le fournisseur, il dit
  /// seulement ce qui sera paye.
  final bool unique;
  final PlanPrice? prix;
  final bool enCours;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final tarif = prix;

    // SANS TARIF PUBLIE DANS SA DEVISE, LE BOUTON EST ETEINT ET LE DIT.
    // Le serveur refuserait de toute facon (le fournisseur ne
    // facture pas dans cette devise), mais un bouton vif menant a un refus
    // vaut moins qu'un bouton mort qui explique.
    if (tarif == null) {
      return WoussonButton.secondary(
        label: context.l10n.billMethodUnavailable(methode.label),
        icon: _icone(methode.kind),
        expanded: true,
        onPressed: null,
      );
    }

    final montant = formatAmount(tarif.amount, tarif.currency);
    final prixDit = tarif.billingInterval == BillingInterval.year.wireName
        ? context.l10n.billPerYearExclTax(montant)
        : context.l10n.billPerMonthExclTax(montant);

    if (unique) {
      return WoussonButton.primary(
        label: context.l10n.billPayPrice(prixDit),
        icon: _icone(methode.kind),
        expanded: true,
        loading: enCours,
        onPressed: onPressed,
      );
    }

    return WoussonButton.secondary(
      label: context.l10n.billMethodPrice(methode.label, prixDit),
      icon: _icone(methode.kind),
      expanded: true,
      loading: enCours,
      onPressed: onPressed,
    );
  }
}

class _EtatCard extends StatelessWidget {
  const _EtatCard({required this.state});

  final SubscriptionState? state;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    // AUCUN ABONNEMENT N'EST PAS UN IMPAYE. Une organisation qui n'a jamais
    // rien souscrit ecrit normalement : le dire evite qu'elle croie devoir
    // payer pour continuer.
    if (state == null) {
      return WoussonCard(
        title: context.l10n.billNoneTitle,
        child: Text(context.l10n.billNoneDescription),
      );
    }

    final etat = state!;
    if (etat.exempt) {
      return WoussonCard(
        title: context.l10n.billExemptTitle,
        child: Text(context.l10n.billExemptBody),
      );
    }
    final grace = etat.graceEnd;
    return WoussonCard(
      title: etat.planName ?? context.l10n.billSubscription,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          WoussonBadge(
            label: etat.isLocked
                ? context.l10n.billEntrySuspended
                : grace != null
                ? context.l10n.billPastDue
                : context.l10n.billActive,
            tone: etat.isLocked
                ? WoussonBadgeTone.critical
                : grace != null
                ? WoussonBadgeTone.pending
                : WoussonBadgeTone.positive,
          ),
          if (grace != null) ...<Widget>[
            const SizedBox(height: WoussonSpacing.sm),
            WoussonNotification(
              message: context.l10n.billGraceUntil(_jour(grace)),
            ),
          ] else if (etat.currentPeriodEnd != null) ...<Widget>[
            const SizedBox(height: WoussonSpacing.sm),
            Text(
              etat.isLocked
                  ? context.l10n.billPeriodEnded(_jour(etat.currentPeriodEnd!))
                  : etat.status == 'trialing'
                  ? context.l10n.billTrialUntil(_jour(etat.currentPeriodEnd!))
                  : context.l10n.billValidUntil(_jour(etat.currentPeriodEnd!)),
              style: theme.textTheme.bodyMedium,
            ),
          ],
          if (etat.cancelAtPeriodEnd) ...<Widget>[
            const SizedBox(height: WoussonSpacing.sm),
            WoussonNotification(message: context.l10n.billNoRenewal),
          ],
          if (etat.isLocked) ...<Widget>[
            const SizedBox(height: WoussonSpacing.sm),
            Text(
              context.l10n.billDataReadable,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: WoussonColors.textMuted,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _HistoriqueSection extends ConsumerWidget {
  const _HistoriqueSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final paiements = ref.watch(subscriptionPaymentsProvider);
    // SEULS LES REGLEMENTS ABOUTIS OU REFUSES : une intention en attente est
    // interne, elle ne se montre pas.
    final liste = (paiements.value ?? <SubscriptionPayment>[])
        .where((p) => p.isSettledOrDeclined)
        .toList(growable: false);
    if (liste.isEmpty) return const SizedBox.shrink();

    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(context.l10n.billHistory, style: theme.textTheme.titleMedium),
        const SizedBox(height: WoussonSpacing.sm),
        for (final paiement in liste)
          Padding(
            padding: const EdgeInsets.only(bottom: WoussonSpacing.sm),
            child: WoussonCard(
              title: formatAmount(paiement.amount, paiement.currency),
              subtitle: context.l10n.billPaymentLine(
                _jour(paiement.createdAt),
                paiement.billingInterval == BillingInterval.year.wireName
                    ? context.l10n.billFormulaYearly
                    : context.l10n.billFormulaMonthly,
              ),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  if (paiement.invoiceUrl != null) ...<Widget>[
                    TextButton.icon(
                      icon: const Icon(Icons.receipt_long_outlined),
                      label: Text(context.l10n.billInvoice),
                      onPressed: () => launchUrl(
                        Uri.parse(paiement.invoiceUrl!),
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
            ),
          ),
      ],
    );
  }
}

String _jour(DateTime date) =>
    '${date.day.toString().padLeft(2, '0')}/'
    '${date.month.toString().padLeft(2, '0')}/${date.year}';
