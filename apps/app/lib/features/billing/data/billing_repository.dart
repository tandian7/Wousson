import 'package:supabase_flutter/supabase_flutter.dart' as supabase;

import '../../../core/i18n/l10n.dart';
import '../domain/billing.dart';

/// Acces a l'abonnement et a son reglement.
///
/// UNE SEULE PORTE POUR LES TROIS FOURNISSEURS. L'application demande
/// « ouvre un reglement chez `orange_money` pour l'offre `standard` » et
/// recoit une reference, un montant et parfois une adresse. Elle n'appelle
/// jamais Stripe, PayPal ni Orange Money : ni cle, ni signature, ni SDK
/// n'entrent dans le binaire (ADR-019).
///
/// LE MONTANT VIENT DU SERVEUR. Il n'y a volontairement aucun parametre de
/// montant ni de devise dans ce fichier : le tarif est lu dans
/// `plan_prices`, et la devise deduite de ce que le fournisseur accepte.
abstract interface class BillingRepository {
  /// Moyens de paiement proposes, dans l'ordre voulu par la base.
  Future<List<PaymentMethodOption>> methods();

  /// L'offre et ses tarifs, une ligne par devise publiee.
  Future<PlanOffer?> offer(String planCode);

  /// L'abonnement de l'organisation, ou `null` si elle n'en a aucun.
  ///
  /// L'ABSENCE D'ABONNEMENT N'EST PAS UN IMPAYE : une organisation qui n'a
  /// jamais rien souscrit ecrit normalement.
  Future<SubscriptionState?> subscription();

  /// Reglements de l'organisation, du plus recent au plus ancien.
  Future<List<SubscriptionPayment>> payments({int limit = 20});

  /// Ouvre un reglement et rend de quoi payer.
  ///
  /// IDEMPOTENTE. Deux appuis sur le meme bouton rendent la meme
  /// reference : sans cela le client paierait contre l'une des deux, et
  /// l'autre resterait en attente pour toujours.
  Future<CheckoutIntent> startCheckout({
    required String planCode,
    required String provider,
    BillingInterval interval = BillingInterval.month,
  });

  /// Abandonne une intention non reglee.
  Future<void> cancelCheckout(String reference);

  /// Demande a ne pas renouveler. NE COUPE RIEN : la periode payee va a son
  /// terme. Refusee pour un abonnement pilote par un fournisseur, qui se
  /// resilie dans son portail.
  Future<void> setCancelAtPeriodEnd(bool cancel);

  /// Adresse du portail du fournisseur : carte, factures, resiliation.
  Future<Uri> portalUrl();
}

class SupabaseBillingRepository implements BillingRepository {
  const SupabaseBillingRepository(this._client);

  final supabase.SupabaseClient _client;

  @override
  Future<List<PaymentMethodOption>> methods() async {
    // `is_client_selectable` N'EST PAS FILTRE ICI. La policy ne rend deja
    // que les fournisseurs actifs, et la colonne dit lesquels sont
    // proposables : filtrer cote client masquerait une ligne mal posee au
    // lieu de la montrer.
    final rows = await _client
        .from('payment_providers')
        .select()
        .eq('is_client_selectable', true)
        .order('sort_order');

    return rows.map(PaymentMethodOption.fromRow).toList(growable: false);
  }

  @override
  Future<PlanOffer?> offer(String planCode) async {
    // UNE SEULE REQUETE. Les tarifs sans leur offre ne disent rien : c'est
    // la periodicite du plan qui decide desquels comptent.
    final row = await _client
        .from('plans')
        .select(
          'code, name, billing_interval, '
          'plan_prices(currency, amount, billing_interval, is_active)',
        )
        .eq('code', planCode)
        .maybeSingle();

    return row == null ? null : PlanOffer.fromRow(row);
  }

  @override
  Future<SubscriptionState?> subscription() async {
    final row = await _client
        .from('subscriptions')
        .select(
          'status, current_period_end, cancel_at_period_end, '
          'provider_subscription_id, plans(name)',
        )
        .maybeSingle();

    final state = row == null ? null : SubscriptionState.fromRow(row);

    // L'ACCES OFFERT SE LIT DU SERVEUR, jamais d'une date recalculee ici.
    final exempt = await _client.rpc<bool>('organization_billing_exempt');
    return exempt == true ? SubscriptionState.exempted(state) : state;
  }

  @override
  Future<List<SubscriptionPayment>> payments({int limit = 20}) async {
    // UNE TENTATIVE ABANDONNEE N'EST PAS UN PAIEMENT. Une page Checkout
    // fermee ou un essai reporte laissent une intention annulee ou
    // perimee : la montrer en rouge ferait croire a un echec.
    final rows = await _client
        .from('subscription_payments')
        .select()
        .not('status', 'in', '(cancelled,expired)')
        .order('created_at', ascending: false)
        .limit(limit);

    return rows.map(SubscriptionPayment.fromRow).toList(growable: false);
  }

  @override
  Future<CheckoutIntent> startCheckout({
    required String planCode,
    required String provider,
    BillingInterval interval = BillingInterval.month,
  }) async {
    // PAR L'EDGE FUNCTION, ET NON PAR UN `rpc` DIRECT. La fonction SQL
    // ouvre l'intention ; c'est l'adaptateur, cote serveur, qui demande sa
    // page de paiement au fournisseur. Appeler `start_subscription_checkout`
    // d'ici rendrait une reference sans jamais ouvrir de page.
    final response = await _client.functions.invoke(
      'payments-checkout',
      body: <String, Object?>{
        'provider': provider,
        'plan_code': planCode,
        'billing_interval': interval.wireName,
      },
    );

    final data = response.data;
    if (data is! Map) {
      throw supabase.FunctionException(
        status: response.status,
        details: currentL10n.billUnexpectedResponse,
      );
    }

    final json = Map<String, dynamic>.from(data);

    // LE MESSAGE DU SERVEUR EST ECRIT POUR ETRE LU : « PayPal ne regle pas
    // en GNF. Aucun tarif n'est publie dans une devise qu'il accepte. » Le
    // remplacer par un texte generique priverait le responsable de la seule
    // information qui lui permette d'agir.
    if (response.status >= 400) {
      throw supabase.FunctionException(
        status: response.status,
        details: json['error'] ?? currentL10n.billPrepareFailed,
      );
    }

    return CheckoutIntent.fromJson(json);
  }

  @override
  Future<void> cancelCheckout(String reference) async {
    await _client.rpc<Map<String, dynamic>>(
      'cancel_subscription_checkout',
      params: <String, Object?>{'p_reference': reference},
    );
  }

  @override
  Future<void> setCancelAtPeriodEnd(bool cancel) async {
    await _client.rpc<Map<String, dynamic>>(
      'request_subscription_cancellation',
      params: <String, Object?>{'p_cancel': cancel},
    );
  }

  @override
  Future<Uri> portalUrl() async {
    final response = await _client.functions.invoke('billing-portal');
    final data = response.data;
    final url = data is Map ? data['url'] : null;
    if (response.status >= 400 || url is! String) {
      throw supabase.FunctionException(
        status: response.status,
        details: data is Map
            ? data['error'] ?? currentL10n.billUnexpectedResponse
            : currentL10n.billUnexpectedResponse,
      );
    }
    return Uri.parse(url);
  }
}
