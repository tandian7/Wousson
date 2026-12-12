import 'package:flutter_test/flutter_test.dart';
import 'package:wousson/features/billing/domain/billing.dart';

SubscriptionPayment paiement(String reference, PaymentStatus status) =>
    SubscriptionPayment(
      id: 'id',
      reference: reference,
      provider: 'paddle',
      status: status,
      amount: 22,
      currency: 'EUR',
      createdAt: DateTime(2026, 12, 11),
      expiresAt: DateTime(2027, 12, 11),
    );

void main() {
  group('un seul tarif : le mensuel', () {
    const carte = PaymentMethodOption(
      code: 'paddle',
      label: 'Carte bancaire',
      kind: 'card',
      currencies: <String>['EUR'],
      hostedCheckout: true,
    );
    final offre = PlanOffer.fromRow(<String, dynamic>{
      'code': 'standard',
      'name': 'Wousson',
      'billing_interval': 'month',
      'plan_prices': <Map<String, dynamic>>[
        <String, dynamic>{
          'currency': 'EUR',
          'amount': 22,
          'billing_interval': 'month',
          'is_active': true,
        },
        <String, dynamic>{
          'currency': 'EUR',
          'amount': 220,
          'billing_interval': 'year',
          'is_active': false,
        },
      ],
    });

    test('le mensuel de l’offre', () {
      expect(offre.priceFor(carte)!.amount, 22);
    });

    test('un tarif annuel désactivé n’est pas proposé', () {
      expect(offre.prices, hasLength(1));
      expect(offre.prices.single.billingInterval, 'month');
    });
  });

  group('la confirmation vient des règlements du serveur', () {
    test('règlement enregistré : confirmé', () {
      expect(
        confirmationOf(<SubscriptionPayment>[
          paiement('WSN-A', PaymentStatus.succeeded),
        ], 'WSN-A'),
        PaymentConfirmation.confirmed,
      );
    });

    test('en attente, en cours ou inconnu : jamais confirmé', () {
      final liste = <SubscriptionPayment>[
        paiement('WSN-A', PaymentStatus.pending),
        paiement('WSN-B', PaymentStatus.processing),
      ];
      expect(confirmationOf(liste, 'WSN-A'), PaymentConfirmation.pending);
      expect(confirmationOf(liste, 'WSN-B'), PaymentConfirmation.pending);
      expect(confirmationOf(liste, 'WSN-Z'), PaymentConfirmation.pending);
      expect(confirmationOf(const [], 'WSN-A'), PaymentConfirmation.pending);
    });

    test('un autre règlement réussi ne confirme pas celui-ci', () {
      expect(
        confirmationOf(<SubscriptionPayment>[
          paiement('WSN-OLD', PaymentStatus.succeeded),
          paiement('WSN-A', PaymentStatus.pending),
        ], 'WSN-A'),
        PaymentConfirmation.pending,
      );
    });

    test('refusé : échec', () {
      expect(
        confirmationOf(<SubscriptionPayment>[
          paiement('WSN-A', PaymentStatus.failed),
        ], 'WSN-A'),
        PaymentConfirmation.failed,
      );
    });
  });

  group('la superposition ne porte que le jeton public et la transaction', () {
    test('lue du serveur', () {
      final o = CheckoutOverlay.tryParse(<String, dynamic>{
        'client_token': 'test_abc',
        'environment': 'sandbox',
        'transaction_id': 'txn_1',
      })!;
      expect(o.sandbox, isTrue);
      expect(o.transactionId, 'txn_1');
    });

    test('production', () {
      final o = CheckoutOverlay.tryParse(<String, dynamic>{
        'client_token': 'live_abc',
        'environment': 'production',
        'transaction_id': 'txn_1',
      })!;
      expect(o.sandbox, isFalse);
    });

    test('incomplète ou absente : aucune superposition', () {
      expect(CheckoutOverlay.tryParse(null), isNull);
      expect(
        CheckoutOverlay.tryParse(<String, dynamic>{'client_token': 'x'}),
        isNull,
      );
      expect(
        CheckoutOverlay.tryParse(<String, dynamic>{
          'client_token': '',
          'transaction_id': 't',
        }),
        isNull,
      );
    });
  });
}
