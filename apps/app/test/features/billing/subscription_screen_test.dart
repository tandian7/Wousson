import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wousson/app/providers.dart';
import 'package:wousson/features/billing/domain/billing.dart';
import 'package:wousson/features/billing/presentation/billing_providers.dart';
import 'package:wousson/features/billing/presentation/billing_summary.dart';
import 'package:wousson/features/billing/presentation/subscription_history_screen.dart';
import 'package:wousson/features/billing/presentation/subscription_screen.dart';
import 'package:wousson/l10n/generated/app_localizations.dart';

/// Un seul bouton pour payer, aucune référence montrée au client.
void main() {
  const carte = PaymentMethodOption(
    code: 'paddle',
    label: 'Carte bancaire',
    kind: 'card',
    currencies: <String>['EUR'],
    hostedCheckout: true,
  );

  const offre = PlanOffer(
    code: 'standard',
    name: 'Standard',
    billingInterval: 'month',
    prices: <PlanPrice>[
      PlanPrice(currency: 'EUR', amount: 22, billingInterval: 'month'),
      PlanPrice(currency: 'EUR', amount: 220, billingInterval: 'year'),
    ],
  );

  SubscriptionPayment reglement(
    String reference,
    PaymentStatus status, {
    String interval = 'month',
  }) => SubscriptionPayment(
    id: 'id-$reference',
    reference: reference,
    provider: 'paddle',
    status: status,
    amount: 22,
    currency: 'EUR',
    createdAt: DateTime(2026, 12, 11),
    expiresAt: DateTime(2099),
    billingInterval: interval,
  );

  Future<void> pump(
    WidgetTester tester, {
    List<PaymentMethodOption> moyens = const <PaymentMethodOption>[carte],
    List<SubscriptionPayment> paiements = const <SubscriptionPayment>[],
    SubscriptionState? abonnement,
    Widget ecran = const SubscriptionScreen(),
  }) async {
    await tester.binding.setSurfaceSize(const Size(1000, 1600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          subscriptionStateProvider.overrideWith(
            (ref) async =>
                abonnement ??
                SubscriptionState(
                  status: 'trialing',
                  currentPeriodEnd: DateTime.now().subtract(
                    const Duration(days: 1),
                  ),
                ),
          ),
          paymentMethodsProvider.overrideWith((ref) async => moyens),
          planOfferProvider.overrideWith((ref) async => offre),
          subscriptionPaymentsProvider.overrideWith((ref) async => paiements),
          workingCurrencyProvider.overrideWithValue('EUR'),
        ],
        child: MaterialApp(
          locale: const Locale('fr'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(body: ecran),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('un seul moyen : un bouton « Payer », pas de choix', (
    tester,
  ) async {
    await pump(tester);

    expect(find.textContaining('Payer 22'), findsOneWidget);
    expect(find.textContaining('HT par mois'), findsOneWidget);
    expect(find.text('Choisir un moyen de paiement'), findsNothing);
    expect(find.textContaining('Carte bancaire'), findsNothing);

    await tester.tap(find.text('Annuelle, deux mois offerts'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Payer 220'), findsOneWidget);
    expect(find.textContaining('HT par an'), findsOneWidget);
  });

  testWidgets('une intention en attente ne montre ni référence ni bouton', (
    tester,
  ) async {
    await pump(
      tester,
      paiements: <SubscriptionPayment>[
        reglement('WSN-ABCDEF', PaymentStatus.pending),
      ],
    );

    expect(find.textContaining('WSN-'), findsNothing);
    expect(find.text('Règlement en attente'), findsNothing);
    expect(find.text('Copier'), findsNothing);
    expect(find.text('Abandonner'), findsNothing);
    expect(find.text('Historique'), findsNothing);
    expect(find.textContaining('Payer 22'), findsOneWidget);
  });

  testWidgets('l’historique ne garde que le réglé et le refusé', (
    tester,
  ) async {
    await pump(
      tester,
      paiements: <SubscriptionPayment>[
        reglement('WSN-AAAAAA', PaymentStatus.pending),
        reglement('WSN-BBBBBB', PaymentStatus.processing),
        reglement('WSN-CCCCCC', PaymentStatus.succeeded, interval: 'year'),
        reglement('WSN-DDDDDD', PaymentStatus.failed),
      ],
      ecran: const SubscriptionHistoryScreen(),
    );

    expect(find.text('Annuelle, le 11/12/2026'), findsOneWidget);
    expect(find.text('Mensuelle, le 11/12/2026'), findsOneWidget);
    expect(find.text('Réglé'), findsOneWidget);
    expect(find.textContaining('WSN-'), findsNothing);
  });

  testWidgets('sans paiement, l’historique le dit', (tester) async {
    await pump(tester, ecran: const SubscriptionHistoryScreen());

    expect(find.text('Aucun paiement'), findsOneWidget);
  });

  group('le résumé : régler ou gérer, jamais les deux', () {
    testWidgets('rien de réglé : Régler, pas Gérer', (tester) async {
      await pump(tester, ecran: const BillingSummary());

      expect(find.text('Régler l’abonnement'), findsOneWidget);
      expect(find.text('Gérer mon abonnement'), findsNothing);
      expect(find.text('Historique des paiements'), findsOneWidget);
    });

    testWidgets('réglé en ligne : Gérer, pas Régler', (tester) async {
      await pump(
        tester,
        ecran: const BillingSummary(),
        abonnement: SubscriptionState(
          status: 'active',
          currentPeriodEnd: DateTime(2099, 1, 12),
          managedByProvider: true,
        ),
      );

      expect(find.text('Gérer mon abonnement'), findsOneWidget);
      expect(find.text('Régler l’abonnement'), findsNothing);
      expect(find.text('Valable jusqu’au 12/01/2099'), findsOneWidget);
      expect(find.text('Historique des paiements'), findsOneWidget);
    });

    testWidgets('accès offert : ni l’un ni l’autre', (tester) async {
      await pump(
        tester,
        ecran: const BillingSummary(),
        abonnement: SubscriptionState.exempted(null),
      );

      expect(find.text('Gérer mon abonnement'), findsNothing);
      expect(find.text('Régler l’abonnement'), findsNothing);
    });
  });

  testWidgets('plusieurs moyens : le choix reste proposé', (tester) async {
    const autre = PaymentMethodOption(
      code: 'autre',
      label: 'Autre moyen',
      kind: 'wallet',
      currencies: <String>['EUR'],
      hostedCheckout: true,
    );
    await pump(tester, moyens: const <PaymentMethodOption>[carte, autre]);

    expect(find.text('Choisir un moyen de paiement'), findsOneWidget);
    expect(find.textContaining('Carte bancaire, 22'), findsOneWidget);
    expect(find.textContaining('Autre moyen, 22'), findsOneWidget);
  });
}
