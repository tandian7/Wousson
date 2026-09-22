import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../app/shell/navigation_layout.dart' show SiteEntry;
import '../../../app/theme/wousson_colors.dart';
import '../../../app/theme/wousson_theme.dart';
import '../../../core/errors/user_message.dart';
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
class SubscriptionScreen extends ConsumerStatefulWidget {
  const SubscriptionScreen({super.key});

  @override
  ConsumerState<SubscriptionScreen> createState() => _SubscriptionScreenState();
}

class _SubscriptionScreenState extends ConsumerState<SubscriptionScreen> {
  /// Code du fournisseur en cours de demande. Sert a n'animer que le
  /// bouton sur lequel on a appuye.
  String? _enCours;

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
        action: 'Le règlement n’a pas pu être préparé.',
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
              action: 'La référence n’a pas pu être abandonnée.',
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
      return const WoussonLoader(message: 'Chargement de l’abonnement');
    }

    final erreur = etat.error ?? methodes.error ?? offre.error;
    if (erreur != null) {
      return WoussonErrorState(
        title: 'Abonnement indisponible',
        description:
            'L’état de votre abonnement n’a pas pu être lu. Vérifiez votre '
            'connexion, puis réessayez.',
        details: '$erreur',
        onRetry: () => ref
          ..invalidate(subscriptionStateProvider)
          ..invalidate(paymentMethodsProvider)
          ..invalidate(planOfferProvider),
      );
    }

    final moyens = methodes.value ?? <PaymentMethodOption>[];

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

          // UNE REFERENCE DEJA TIREE SE REPREND. L'afficher avant les
          // boutons evite qu'un client en demande une seconde, paie contre
          // l'une, et laisse l'autre en attente pour toujours.
          if (ouvert.value != null) ...<Widget>[
            _ReferenceCard(
              payment: ouvert.value!,
              onCancel: () => _annuler(ouvert.value!.reference),
            ),
            const SizedBox(height: WoussonSpacing.lg),
          ],

          if (moyens.isEmpty)
            const _ReglementParContact()
          else ...<Widget>[
            Text(
              'Choisir un moyen de paiement',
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
                // L'offre a deux tarifs, 150 000 GNF chez Orange Money,
                // 17 EUR chez PayPal et Stripe, et personne ne doit
                // decouvrir lequel le concerne sur la page du fournisseur.
                prix: offre.value?.priceFor(methode),
                enCours: _enCours == methode.code,
                onPressed: _enCours == null ? () => _payer(methode.code) : null,
              ),
            ),

          const SizedBox(height: WoussonSpacing.lg),
          const _HistoriqueSection(),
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
    return const Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        WoussonCard(
          title: 'Régler votre abonnement',
          child: Text(
            'Le paiement en ligne n’est pas encore ouvert. Pour régler ou '
            'prolonger votre abonnement, contactez l’équipe Wousson : la '
            'période est prolongée dès réception du règlement.',
          ),
        ),
        SizedBox(height: WoussonSpacing.sm),
        WoussonSiteLinkGroup(
          entries: <SiteEntry>[
            SiteEntry(
              page: PublicSitePage.contact,
              label: 'Contacter Wousson',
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
        label: '${methode.label}, indisponible',
        icon: _icone(methode.kind),
        expanded: true,
        onPressed: null,
      );
    }

    return WoussonButton.secondary(
      label: '${methode.label}, ${formatAmount(tarif.amount, tarif.currency)}',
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
      return const WoussonCard(
        title: 'Aucun abonnement',
        child: Text(
          'Votre organisation n’a pas encore d’abonnement. La saisie reste '
          'ouverte.',
        ),
      );
    }

    final etat = state!;
    return WoussonCard(
      title: etat.planName ?? 'Abonnement',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          WoussonBadge(
            label: etat.isLocked ? 'Saisie suspendue' : 'Actif',
            tone: etat.isLocked
                ? WoussonBadgeTone.critical
                : WoussonBadgeTone.positive,
          ),
          if (etat.currentPeriodEnd != null) ...<Widget>[
            const SizedBox(height: WoussonSpacing.sm),
            Text(
              etat.isLocked
                  ? 'Période terminée le ${_jour(etat.currentPeriodEnd!)}'
                  : 'Valable jusqu’au ${_jour(etat.currentPeriodEnd!)}',
              style: theme.textTheme.bodyMedium,
            ),
          ],
          if (etat.cancelAtPeriodEnd) ...<Widget>[
            const SizedBox(height: WoussonSpacing.sm),
            const WoussonNotification(
              message:
                  'Vous avez demande à ne pas renouveler. La période en cours '
                  'va à son terme.',
            ),
          ],
          if (etat.isLocked) ...<Widget>[
            const SizedBox(height: WoussonSpacing.sm),
            Text(
              'Vos données restent consultables. Réglez pour rouvrir la '
              'saisie.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: WoussonColors.blueLight,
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
      title: 'Règlement en attente',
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
            'Indiquez cette référence avec votre paiement. Elle vaut jusqu’au '
            '${_jour(payment.expiresAt)}.',
            style: theme.textTheme.bodyMedium,
          ),
          const SizedBox(height: WoussonSpacing.md),
          Row(
            children: <Widget>[
              Expanded(
                child: WoussonButton.secondary(
                  label: 'Copier',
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
                  label: 'Abandonner',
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
        Text('Historique', style: theme.textTheme.titleMedium),
        const SizedBox(height: WoussonSpacing.sm),
        for (final paiement in liste)
          Padding(
            padding: const EdgeInsets.only(bottom: WoussonSpacing.sm),
            child: WoussonCard(
              title: formatAmount(paiement.amount, paiement.currency),
              subtitle:
                  '${paiement.reference}, le ${_jour(paiement.createdAt)}',
              trailing: WoussonBadge(
                label: paiement.status.label,
                tone: switch (paiement.status) {
                  PaymentStatus.succeeded => WoussonBadgeTone.positive,
                  PaymentStatus.pending ||
                  PaymentStatus.processing => WoussonBadgeTone.pending,
                  _ => WoussonBadgeTone.critical,
                },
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
