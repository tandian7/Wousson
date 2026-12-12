/// L'abonnement vu du client : ce qu'il paie, comment, et ou en est le
/// reglement.
///
/// AUCUN NOM DE FOURNISSEUR N'APPARAIT DANS CE FICHIER. Les moyens de
/// paiement sont des lignes lues en base ; l'application les affiche sans
/// savoir lequel est une carte et lequel est un rail mobile. C'est ce qui
/// permet d'en ajouter un quatrieme sans toucher a Flutter (ADR-019).
library;

import '../../../core/i18n/l10n.dart';

/// Statut interne d'un reglement, independant de celui du fournisseur.
///
/// La traduction depuis `checkout.session.completed`, `SUCCESSFUL` ou
/// `PAYMENT.CAPTURE.COMPLETED` est faite par l'adaptateur, cote serveur.
enum PaymentStatus {
  pending('pending'),
  processing('processing'),
  succeeded('succeeded'),
  failed('failed'),
  cancelled('cancelled'),
  refunded('refunded'),
  expired('expired');

  const PaymentStatus(this.wireName);

  final String wireName;

  String labelIn(AppLocalizations l) => switch (this) {
    PaymentStatus.pending => l.payStatusPending,
    PaymentStatus.processing => l.payStatusProcessing,
    PaymentStatus.succeeded => l.payStatusSucceeded,
    PaymentStatus.failed => l.payStatusFailed,
    PaymentStatus.cancelled => l.payStatusCancelled,
    PaymentStatus.refunded => l.payStatusRefunded,
    PaymentStatus.expired => l.payStatusExpired,
  };

  /// Une valeur inconnue vaut `null` : on n'invente pas un statut de
  /// paiement, et surtout pas un statut favorable.
  static PaymentStatus? tryParse(String? value) {
    if (value == null) return null;
    for (final status in PaymentStatus.values) {
      if (status.wireName == value) return status;
    }
    return null;
  }

  /// L'argent n'est pas encore arrive, mais la reference vaut toujours.
  bool get isOpen => this == pending || this == processing;
}

/// La periodicite que le client choisit. Il ne choisit rien d'autre : le
/// tarif est lu en base par le serveur.
enum BillingInterval {
  month('month'),
  year('year');

  const BillingInterval(this.wireName);

  final String wireName;
}

/// Un moyen de paiement propose, tel que la base le decrit.
class PaymentMethodOption {
  const PaymentMethodOption({
    required this.code,
    required this.label,
    required this.kind,
    required this.currencies,
    required this.hostedCheckout,
  });

  factory PaymentMethodOption.fromRow(Map<String, dynamic> row) {
    return PaymentMethodOption(
      code: row['code'] as String,
      label: row['label'] as String,
      kind: row['kind'] as String? ?? 'mobile_money',
      currencies: (row['currencies'] as List<dynamic>? ?? <dynamic>[])
          .map((c) => '$c'.trim())
          .toList(growable: false),
      hostedCheckout: row['hosted_checkout'] as bool? ?? false,
    );
  }

  final String code;
  final String label;

  /// `mobile_money`, `card`, `wallet` ou `offline`. Ne sert qu'a choisir
  /// une icone : aucune regle ne s'y appuie.
  final String kind;

  final List<String> currencies;

  /// Vrai si le fournisseur ouvre une page de paiement. Faux signifie que
  /// le client part avec sa reference et compose lui-meme.
  final bool hostedCheckout;
}

/// Un tarif publie, dans une devise.
class PlanPrice {
  const PlanPrice({
    required this.currency,
    required this.amount,
    required this.billingInterval,
  });

  factory PlanPrice.fromRow(Map<String, dynamic> row) {
    return PlanPrice(
      currency: (row['currency'] as String).trim(),
      amount: (row['amount'] as num).toDouble(),
      billingInterval: row['billing_interval'] as String,
    );
  }

  final String currency;
  final double amount;
  final String billingInterval;
}

/// L'offre, et ce qu'elle coute selon la devise.
///
/// DEUX PRIX, PARCE QU'IL Y A DEUX PUBLICS : 150 000 GNF et 22 EUR hors
/// taxe. Ce ne sont pas deux ecritures d'un meme montant, aucune
/// conversion n'a lieu nulle part.
class PlanOffer {
  const PlanOffer({
    required this.code,
    required this.name,
    required this.billingInterval,
    required this.prices,
  });

  factory PlanOffer.fromRow(Map<String, dynamic> row) {
    final interval = row['billing_interval'] as String;
    final rows = (row['plan_prices'] as List<dynamic>? ?? <dynamic>[])
        .cast<Map<String, dynamic>>()
        .where((p) => p['is_active'] as bool? ?? true)
        .map(PlanPrice.fromRow);

    return PlanOffer(
      code: row['code'] as String,
      name: row['name'] as String,
      billingInterval: interval,
      prices: rows.toList(growable: false),
    );
  }

  final String code;
  final String name;
  final String billingInterval;
  final List<PlanPrice> prices;

  /// Ce que coutera un reglement chez un fournisseur donne.
  ///
  /// POUR L'AFFICHAGE SEULEMENT. La regle est celle de
  /// `start_subscription_checkout` : la devise de l'organisation si le
  /// fournisseur la debite, sinon sa premiere devise qui a un tarif. C'est
  /// le serveur qui arrete le montant facture ; ici, il s'agit de ne pas
  /// envoyer quelqu'un payer sans lui avoir dit combien.
  PlanPrice? priceFor(
    PaymentMethodOption method, {
    String? preferredCurrency,
    BillingInterval? interval,
  }) {
    final periode = interval?.wireName ?? billingInterval;
    final ordre = <String>[
      if (preferredCurrency != null &&
          method.currencies.contains(preferredCurrency))
        preferredCurrency,
      ...method.currencies,
    ];
    for (final currency in ordre) {
      for (final price in prices) {
        if (price.currency == currency && price.billingInterval == periode) {
          return price;
        }
      }
    }
    return null;
  }
}

/// Un reglement d'abonnement, de l'intention au denouement.
class SubscriptionPayment {
  const SubscriptionPayment({
    required this.id,
    required this.reference,
    required this.provider,
    required this.status,
    required this.amount,
    required this.currency,
    required this.createdAt,
    required this.expiresAt,
    this.billingInterval,
    this.checkoutUrl,
    this.settledAt,
    this.failureReason,
    this.invoiceUrl,
  });

  factory SubscriptionPayment.fromRow(Map<String, dynamic> row) {
    return SubscriptionPayment(
      id: row['id'] as String,
      reference: row['reference'] as String,
      provider: row['provider'] as String,
      status:
          PaymentStatus.tryParse(row['status'] as String?) ??
          PaymentStatus.pending,
      amount: (row['amount'] as num).toDouble(),
      currency: (row['currency'] as String).trim(),
      createdAt: DateTime.parse(row['created_at'] as String),
      expiresAt: DateTime.parse(row['expires_at'] as String),
      billingInterval: row['billing_interval'] as String?,
      checkoutUrl: row['checkout_url'] as String?,
      settledAt: row['settled_at'] == null
          ? null
          : DateTime.parse(row['settled_at'] as String),
      failureReason: row['failure_reason'] as String?,
      invoiceUrl:
          (row['metadata'] as Map<String, dynamic>?)?['invoice_url'] as String?,
    );
  }

  final String id;

  /// `WSN-4F7K2P`. Ce que le client dicte au telephone ou recopie sur un
  /// clavier numerique.
  final String reference;

  final String provider;
  final PaymentStatus status;
  final double amount;
  final String currency;
  final DateTime createdAt;
  final DateTime expiresAt;

  /// `month` ou `year`, la formule payee.
  final String? billingInterval;

  /// Page du fournisseur, quand il en ouvre une.
  final String? checkoutUrl;

  final DateTime? settledAt;
  final String? failureReason;

  /// Facture du fournisseur, quand il en emet une.
  final String? invoiceUrl;

  bool get isExpired => expiresAt.isBefore(DateTime.now());

  /// Ce que le client doit voir dans son historique : un reglement abouti ou
  /// refuse. Une intention en attente ou abandonnee reste interne.
  bool get isSettledOrDeclined =>
      status == PaymentStatus.succeeded ||
      status == PaymentStatus.failed ||
      status == PaymentStatus.refunded;
}

/// De quoi ouvrir la page de paiement en superposition dans le navigateur :
/// le jeton PUBLIC du fournisseur et la transaction que le serveur a deja
/// creee. Aucune cle, aucun montant.
class CheckoutOverlay {
  const CheckoutOverlay({
    required this.clientToken,
    required this.sandbox,
    required this.transactionId,
  });

  static CheckoutOverlay? tryParse(Object? json) {
    if (json is! Map) return null;
    final token = json['client_token'];
    final transaction = json['transaction_id'];
    if (token is! String || transaction is! String) return null;
    if (token.isEmpty || transaction.isEmpty) return null;
    return CheckoutOverlay(
      clientToken: token,
      sandbox: json['environment'] != 'production',
      transactionId: transaction,
    );
  }

  final String clientToken;

  /// Le bac a sable et la production sont deux mondes : le serveur dit
  /// lequel, pour que le navigateur n'en devine pas un autre.
  final bool sandbox;
  final String transactionId;
}

/// Ce que la creation d'une intention a rendu.
class CheckoutIntent {
  const CheckoutIntent({
    required this.paymentId,
    required this.reference,
    required this.provider,
    required this.amount,
    required this.currency,
    required this.expiresAt,
    required this.hosted,
    this.checkoutUrl,
    this.overlay,
    this.providerUnreachable = false,
  });

  factory CheckoutIntent.fromJson(Map<String, dynamic> json) {
    return CheckoutIntent(
      paymentId: json['payment_id'] as String,
      reference: json['reference'] as String,
      provider: json['provider'] as String,
      amount: (json['amount'] as num).toDouble(),
      currency: '${json['currency']}'.trim(),
      expiresAt: DateTime.parse(json['expires_at'] as String),
      hosted: json['hosted'] as bool? ?? false,
      checkoutUrl: json['checkout_url'] as String?,
      overlay: CheckoutOverlay.tryParse(json['overlay']),
      providerUnreachable: json['provider_unreachable'] as bool? ?? false,
    );
  }

  final String paymentId;
  final String reference;
  final String provider;
  final double amount;
  final String currency;
  final DateTime expiresAt;

  /// Vrai quand une page de paiement attend le client.
  final bool hosted;
  final String? checkoutUrl;

  /// Presente quand la page peut s'ouvrir en superposition (Web).
  final CheckoutOverlay? overlay;

  /// Le fournisseur n'a pas repondu. LA REFERENCE RESTE VALIDE : elle est
  /// payable autrement, et c'est pourquoi ce n'est pas une erreur.
  final bool providerUnreachable;
}

/// L'abonnement courant, en lecture seule.
///
/// LE FRONTEND N'EN EST JAMAIS LA SOURCE DE VERITE. Ce qui s'affiche ici
/// sert a lire ; aucune fonctionnalite ne s'ouvre parce que cet objet dit
/// « actif ».
/// Delai pendant lequel un abonnement pilote par un fournisseur reste
/// ouvert apres son echeance. Miroir de `app.provider_grace()` (ADR-038).
const Duration kProviderGrace = Duration(days: 7);

class SubscriptionState {
  const SubscriptionState({
    required this.status,
    this.planName,
    this.currentPeriodEnd,
    this.cancelAtPeriodEnd = false,
    this.managedByProvider = false,
    this.exempt = false,
  });

  /// Acces offert par l'equipe Wousson : le serveur dit que rien ne
  /// restreint cette organisation, quelle que soit sa ligne d'abonnement.
  factory SubscriptionState.exempted(SubscriptionState? row) =>
      SubscriptionState(
        status: 'exempt',
        planName: row?.planName,
        exempt: true,
      );

  factory SubscriptionState.fromRow(Map<String, dynamic> row) {
    final plan = row['plans'] as Map<String, dynamic>?;
    return SubscriptionState(
      status: row['status'] as String,
      planName: plan?['name'] as String?,
      currentPeriodEnd: row['current_period_end'] == null
          ? null
          : DateTime.parse(row['current_period_end'] as String),
      cancelAtPeriodEnd: row['cancel_at_period_end'] as bool? ?? false,
      managedByProvider: row['provider_subscription_id'] != null,
    );
  }

  final String status;
  final String? planName;
  final DateTime? currentPeriodEnd;
  final bool cancelAtPeriodEnd;

  /// Le fournisseur preleve, relance et resilie : l'abonnement se gere
  /// dans son portail, et un impaye a droit au delai de grace.
  final bool managedByProvider;

  /// Vrai quand l'acces est offert : ni verrou, ni grace, ni essai echu.
  /// LU DU SERVEUR (`organization_billing_exempt`), jamais deduit ici.
  final bool exempt;

  /// Tout impayé a sept jours de grâce (ADR-054) ; un abonnement actif piloté
  /// par un fournisseur les garde aussi, le temps du renouvellement. Un essai
  /// n'en a jamais : il est à Wousson, et échu il suspend.
  bool get _graceApplies =>
      status == 'past_due' || (managedByProvider && status == 'active');

  bool get _open => <String>{'trialing', 'active', 'past_due'}.contains(status);

  /// Réglé en ligne et en cours : il se gère dans le portail du fournisseur,
  /// et un second paiement serait refusé par la base. Un essai, lui, se
  /// paie : il n'est jamais chez le fournisseur.
  bool get managedOnline =>
      !exempt &&
      managedByProvider &&
      (status == 'active' || status == 'past_due');

  /// Derniere heure de saisie quand l'echeance est passee sans paiement,
  /// `null` hors delai de grace.
  DateTime? get graceEnd {
    final end = currentPeriodEnd;
    if (exempt || !_graceApplies || !_open || end == null) return null;
    final now = DateTime.now();
    final grace = end.add(kProviderGrace);
    if (status != 'past_due' && end.isAfter(now)) return null;
    return grace.isAfter(now) ? grace : null;
  }

  /// La saisie est-elle suspendue ? Repond a la meme question que
  /// `app.organization_write_locked`, mais POUR L'AFFICHAGE SEULEMENT :
  /// c'est le declencheur PostgreSQL qui refuse reellement l'ecriture.
  bool get isLocked {
    if (exempt) return false;
    if (<String>{'cancelled', 'expired'}.contains(status)) return true;
    final end = currentPeriodEnd;
    if (end == null || !_open) return false;
    final limit = _graceApplies ? end.add(kProviderGrace) : end;
    return !limit.isAfter(DateTime.now());
  }
}

/// Ou en est un reglement, vu du serveur.
enum PaymentConfirmation {
  /// Le serveur n'a pas encore recu l'accord du fournisseur.
  pending,

  /// Un webhook signe l'a enregistre.
  confirmed,

  /// Le fournisseur a refuse ou annule.
  failed,
}

/// Ce que dit le serveur d'un reglement, jamais ce que dit le navigateur.
///
/// LA FERMETURE DE LA PAGE DE PAIEMENT NE PROUVE RIEN : seul le statut
/// ecrit par le webhook signe vaut confirmation. Une reference absente de
/// la liste reste en attente, jamais confirmee.
PaymentConfirmation confirmationOf(
  List<SubscriptionPayment> payments,
  String reference,
) {
  for (final payment in payments) {
    if (payment.reference != reference) continue;
    return switch (payment.status) {
      PaymentStatus.succeeded => PaymentConfirmation.confirmed,
      PaymentStatus.failed ||
      PaymentStatus.cancelled ||
      PaymentStatus.expired => PaymentConfirmation.failed,
      _ => PaymentConfirmation.pending,
    };
  }
  return PaymentConfirmation.pending;
}
