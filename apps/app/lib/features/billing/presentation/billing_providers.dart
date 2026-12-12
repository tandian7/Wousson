import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../data/billing_repository.dart';
import '../domain/billing.dart';

final billingRepositoryProvider = Provider<BillingRepository>((ref) {
  return SupabaseBillingRepository(ref.watch(supabaseClientProvider));
});

/// Moyens de paiement proposes.
///
/// LUS EN BASE, JAMAIS CODES DANS L'INTERFACE. Ajouter Wave le fera
/// apparaitre dans la liste sans qu'aucune ligne de Flutter ne change.
final paymentMethodsProvider = FutureProvider<List<PaymentMethodOption>>((ref) {
  return ref.watch(billingRepositoryProvider).methods();
});

/// Code de l'offre vendue. Une seule aujourd'hui : ajouter une ligne dans
/// `plans` fera apparaitre la seconde sans qu'aucun ecran ne change.
const String kDefaultPlanCode = 'standard';

/// L'offre et ses tarifs, un par devise publiee.
final planOfferProvider = FutureProvider<PlanOffer?>((ref) {
  return ref.watch(billingRepositoryProvider).offer(kDefaultPlanCode);
});

/// L'abonnement courant. `null` quand l'organisation n'en a aucun.
final subscriptionStateProvider = FutureProvider<SubscriptionState?>((ref) {
  return ref.watch(billingRepositoryProvider).subscription();
});

/// Historique des reglements, du plus recent au plus ancien.
final subscriptionPaymentsProvider = FutureProvider<List<SubscriptionPayment>>((
  ref,
) {
  return ref.watch(billingRepositoryProvider).payments();
});

/// Où se lit et se règle l'abonnement : la rubrique Abonnement de Paramètres.
///
/// `/subscription` y redirige : c'est l'adresse de retour que le serveur
/// donne au fournisseur après un paiement.
const String kSubscriptionLocation = '/parametres?tab=abonnement';
