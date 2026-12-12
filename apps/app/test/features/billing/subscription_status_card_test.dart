import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wousson/features/billing/domain/billing.dart';
import 'package:wousson/features/billing/presentation/subscription_status_card.dart';
import 'package:wousson/l10n/generated/app_localizations.dart';

/// L'essai se dit comme tel : « Actif » le ferait passer pour réglé.
void main() {
  Future<void> pump(WidgetTester tester, SubscriptionState state) =>
      tester.pumpWidget(
        MaterialApp(
          locale: const Locale('fr'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(body: SubscriptionStatusCard(state: state)),
        ),
      );

  final later = DateTime.now().add(const Duration(days: 14));

  testWidgets('pendant l’essai, le badge dit « Essai »', (tester) async {
    await pump(
      tester,
      SubscriptionState(status: 'trialing', currentPeriodEnd: later),
    );

    expect(find.text('Essai'), findsOneWidget);
    expect(find.text('Actif'), findsNothing);
    expect(find.textContaining('Essai jusqu’au'), findsOneWidget);
  });

  testWidgets('un abonnement réglé reste « Actif »', (tester) async {
    await pump(
      tester,
      SubscriptionState(status: 'active', currentPeriodEnd: later),
    );

    expect(find.text('Actif'), findsOneWidget);
    expect(find.text('Essai'), findsNothing);
  });
}
