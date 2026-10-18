import 'package:flutter_test/flutter_test.dart';
import 'package:wousson/features/billing/domain/billing.dart';

/// L'affichage repond comme `app.organization_write_locked` (ADR-038).
void main() {
  SubscriptionState etat(String status, Duration fin, {bool pilote = true}) =>
      SubscriptionState(
        status: status,
        currentPeriodEnd: DateTime.now().add(fin),
        managedByProvider: pilote,
      );

  group('sept jours de grâce pour un abonnement piloté', () {
    test('un impayé en cours de période laisse écrire', () {
      final s = etat('past_due', const Duration(days: 10));
      expect(s.isLocked, isFalse);
      expect(s.graceEnd, isNotNull);
    });

    test('trois jours après l’échéance, la saisie reste ouverte', () {
      final s = etat('active', const Duration(days: -3));
      expect(s.isLocked, isFalse);
      expect(
        s.graceEnd!.difference(DateTime.now()).inHours,
        inInclusiveRange(95, 96),
      );
    });

    test('huit jours après, elle est suspendue', () {
      final s = etat('past_due', const Duration(days: -8));
      expect(s.isLocked, isTrue);
      expect(s.graceEnd, isNull);
    });

    test('un abonnement payé n’est pas en grâce', () {
      expect(etat('active', const Duration(days: 20)).graceEnd, isNull);
    });

    test('résilié, il est suspendu tout de suite', () {
      expect(etat('cancelled', const Duration(days: 20)).isLocked, isTrue);
    });
  });

  group('un abonnement manuel ne change pas', () {
    test('un impayé posé par l’équipe suspend tout de suite', () {
      final s = etat('past_due', const Duration(days: 30), pilote: false);
      expect(s.isLocked, isTrue);
      expect(s.graceEnd, isNull);
    });

    test('l’échéance passée suspend sans délai', () {
      expect(
        etat('active', const Duration(hours: -1), pilote: false).isLocked,
        isTrue,
      );
    });
  });

  group('la carte se paie en euros', () {
    const carte = PaymentMethodOption(
      code: 'stripe',
      label: 'Carte bancaire',
      kind: 'card',
      currencies: <String>['EUR'],
      hostedCheckout: true,
    );
    const offre = PlanOffer(
      code: 'standard',
      name: 'Wousson',
      billingInterval: 'month',
      prices: <PlanPrice>[
        PlanPrice(currency: 'GNF', amount: 150000, billingInterval: 'month'),
        PlanPrice(currency: 'EUR', amount: 20, billingInterval: 'month'),
      ],
    );

    test('une organisation en francs guinéens voit 20 EUR', () {
      final prix = offre.priceFor(carte, preferredCurrency: 'GNF')!;
      expect(prix.currency, 'EUR');
      expect(prix.amount, 20);
    });

    test('une organisation en euros voit 20 EUR', () {
      expect(offre.priceFor(carte, preferredCurrency: 'EUR')!.amount, 20);
    });
  });
}
