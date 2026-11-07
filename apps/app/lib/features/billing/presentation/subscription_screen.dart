import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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
/// ON NE PAIE QUE SUR LE WEB (ADR-038). Apple et Google reservent la vente
/// d'un abonnement dans une application de leur magasin a leur propre
/// paiement : sur mobile, l'ecran montre l'etat, sans bouton ni lien.
class SubscriptionScreen extends ConsumerStatefulWidget {
  const SubscriptionScreen({super.key});

  @override
  ConsumerState<SubscriptionScreen> createState() => _SubscriptionScreenState();
}

class _SubscriptionScreenState extends ConsumerState<SubscriptionScreen> {
  /// Code du fournisseur en cours de demande. Sert a n'animer que le
  /// bouton sur lequel on a appuye.
  String? _enCours;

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

  Future<void> _payer(String provider) async {
    setState(() => _enCours = provider);
    try {
      final intent = await ref
          .read(billingRepositoryProvider)
          .startCheckout(planCode: kDefaultPlanCode, provider: provider);

      ref
        ..invalidate(subscriptionPaymentsProvider)
        ..invalidate(subscriptionStateProvider);

      if (!mounted) return;

      // UNE PAGE DE PAIEMENT S'OUVRE, UNE REFERENCE S'AFFICHE. Les deux
      // chemins sont normaux : Orange Money sans Web Payment rend une
      // reference que le client compose lui-meme.
      final url = intent.checkoutUrl;
      if (intent.hosted && url != null) {
        await launchUrl(
          Uri.parse(url),
          mode: LaunchMode.inAppBrowserView,
          webOnlyWindowName: 'wousson_paiement',
        );
      }
    } on Object catch (error) {
      if (!mounted) return;
      final failure = describeFailure(
        error,
        action: context.l10n.billPrepareFailedAction,
      );
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(failure.message)));
    } finally {
      if (mounted) setState(() => _enCours = null);
    }
  }

  Future<void> _annuler(String reference) async {
    try {
      await ref.read(billingRepositoryProvider).cancelCheckout(reference);
      ref.invalidate(subscriptionPaymentsProvider);
    } on Object catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            describeFailure(
              error,
              action: context.l10n.billAbandonFailedAction,
            ).message,
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final etat = ref.watch(subscriptionStateProvider);
    final methodes = ref.watch(paymentMethodsProvider);
    final offre = ref.watch(planOfferProvider);
    final ouvert = ref.watch(openPaymentProvider);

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
    final pilote =
        abonnement != null &&
        abonnement.managedByProvider &&
        abonnement.status != 'cancelled' &&
        abonnement.status != 'expired';

    // Une page de paiement se reprend par son bouton ; seule une reference
    // a dicter merite sa carte.
    final reference = ouvert.value?.checkoutUrl == null ? ouvert.value : null;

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

          if (!kIsWeb)
            WoussonCard(
              title: context.l10n.billPayTitle,
              child: Text(context.l10n.billNotInMobileApp),
            )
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
            ..._paiement(context, moyens, offre.value, devise, reference),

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
    SubscriptionPayment? reference,
  ) {
    return <Widget>[
      // UNE REFERENCE DEJA TIREE SE REPREND. L'afficher avant les
      // boutons evite qu'un client en demande une seconde, paie contre
      // l'une, et laisse l'autre en attente pour toujours.
      if (reference != null) ...<Widget>[
        _ReferenceCard(
          payment: reference,
          onCancel: () => _annuler(reference.reference),
        ),
        const SizedBox(height: WoussonSpacing.lg),
      ],

      if (moyens.isEmpty)
        const _ReglementParContact()
      else ...<Widget>[
        Text(
          context.l10n.billChooseMethod,
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: WoussonSpacing.sm),
      ],

      for (final methode in moyens)
        Padding(
          padding: const EdgeInsets.only(bottom: WoussonSpacing.sm),
          child: _BoutonMoyen(
            methode: methode,
            // LE PRIX SUR LE BOUTON, ET NON APRES LA REDIRECTION.
            // Personne ne doit decouvrir le montant sur la page du
            // fournisseur.
            prix: offre?.priceFor(methode, preferredCurrency: devise),
            enCours: _enCours == methode.code,
            onPressed: _enCours == null ? () => _payer(methode.code) : null,
          ),
        ),
    ];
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
    required this.prix,
    required this.enCours,
    required this.onPressed,
  });

  final PaymentMethodOption methode;
  final PlanPrice? prix;
  final bool enCours;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final tarif = prix;

    // SANS TARIF PUBLIE DANS SA DEVISE, LE BOUTON EST ETEINT ET LE DIT.
    // Le serveur refuserait de toute facon, ni PayPal ni Stripe ne
    // facturent en francs guineens, mais un bouton vif menant a un refus
    // vaut moins qu'un bouton mort qui explique.
    if (tarif == null) {
      return WoussonButton.secondary(
        label: context.l10n.billMethodUnavailable(methode.label),
        icon: _icone(methode.kind),
        expanded: true,
        onPressed: null,
      );
    }

    return WoussonButton.secondary(
      label: context.l10n.billMethodPrice(
        methode.label,
        context.l10n.billPerMonthExclTax(
          formatAmount(tarif.amount, tarif.currency),
        ),
      ),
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

/// La reference, et ce qu'on en fait.
///
/// ELLE EST FAITE POUR ETRE DICTEE. L'alphabet exclut `O`, `I`, `0` et `1`,
/// et l'affichage l'espace largement : elle se lit au telephone a un agent
/// Orange Money.
class _ReferenceCard extends StatelessWidget {
  const _ReferenceCard({required this.payment, required this.onCancel});

  final SubscriptionPayment payment;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return WoussonCard(
      title: context.l10n.billPendingTitle,
      subtitle: formatAmount(payment.amount, payment.currency),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          SelectableText(
            payment.reference,
            style: theme.textTheme.headlineSmall?.copyWith(
              letterSpacing: 3,
              fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(height: WoussonSpacing.sm),
          Text(
            context.l10n.billReferenceHint(_jour(payment.expiresAt)),
            style: theme.textTheme.bodyMedium,
          ),
          const SizedBox(height: WoussonSpacing.md),
          Row(
            children: <Widget>[
              Expanded(
                child: WoussonButton.secondary(
                  label: context.l10n.billCopy,
                  icon: Icons.copy_outlined,
                  onPressed: () async {
                    await Clipboard.setData(
                      ClipboardData(text: payment.reference),
                    );
                  },
                ),
              ),
              const SizedBox(width: WoussonSpacing.sm),
              Expanded(
                child: WoussonButton.secondary(
                  label: context.l10n.billAbandon,
                  icon: Icons.close,
                  onPressed: onCancel,
                ),
              ),
            ],
          ),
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
    final liste = paiements.value ?? <SubscriptionPayment>[];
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
              subtitle: context.l10n.billPaymentOn(
                paiement.reference,
                _jour(paiement.createdAt),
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
                    tone: switch (paiement.status) {
                      PaymentStatus.succeeded => WoussonBadgeTone.positive,
                      PaymentStatus.pending ||
                      PaymentStatus.processing => WoussonBadgeTone.pending,
                      _ => WoussonBadgeTone.critical,
                    },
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
