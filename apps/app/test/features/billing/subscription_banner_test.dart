import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wousson/app/providers.dart';
import 'package:wousson/core/permissions/access_control.dart';
import 'package:wousson/core/permissions/access_scope.dart';
import 'package:wousson/core/permissions/roles.dart';
import 'package:wousson/features/billing/domain/billing.dart';
import 'package:wousson/features/billing/presentation/billing_providers.dart';
import 'package:wousson/features/billing/presentation/subscription_banner.dart';
import 'package:wousson/l10n/generated/app_localizations.dart';
import 'package:wousson/shared/widgets/wousson_notification.dart';

/// La fin d'essai se dit avant qu'une saisie echoue (ADR-023).
void main() {
  Future<void> pump(
    WidgetTester tester, {
    required SubscriptionState? state,
    OrgRole role = OrgRole.farmManager,
    bool onlinePayment = true,
  }) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          subscriptionStateProvider.overrideWith((ref) async => state),
          paymentMethodsProvider.overrideWith(
            (ref) async => onlinePayment
                ? const <PaymentMethodOption>[
                    PaymentMethodOption(
                      code: 'paddle',
                      label: 'Carte',
                      kind: 'card',
                      currencies: <String>['EUR'],
                      hostedCheckout: true,
                    ),
                  ]
                : const <PaymentMethodOption>[],
          ),
          accessProvider.overrideWithValue(
            AccessControl(
              AccessScope(
                userId: 'u',
                organizationId: 'org',
                role: role,
                status: MemberStatus.active,
                farmIds: const <String>{'farm'},
              ),
            ),
          ),
        ],
        child: MaterialApp(
          locale: const Locale('fr'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const Scaffold(body: SubscriptionBanner()),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  SubscriptionState essai(Duration reste) => SubscriptionState(
    status: 'trialing',
    currentPeriodEnd: DateTime.now().add(reste),
  );

  testWidgets('essai échu : le responsable peut écrire ou appeler', (
    tester,
  ) async {
    await pump(tester, state: essai(const Duration(hours: -1)));
    expect(find.text('Votre essai est terminé'), findsOneWidget);
    expect(find.text('Écrire sur WhatsApp'), findsOneWidget);
    expect(find.text('Appeler'), findsOneWidget);
  });

  testWidgets('essai échu : le responsable est invité à régler en ligne', (
    tester,
  ) async {
    await pump(tester, state: essai(const Duration(hours: -1)));
    expect(
      find.textContaining('Réglez votre abonnement pour reprendre la saisie'),
      findsOneWidget,
    );
    expect(find.textContaining('écrivez-nous'), findsNothing);
    expect(find.text('Voir l’abonnement'), findsOneWidget);
  });

  testWidgets('essai échu sans paiement en ligne : écrire ou appeler', (
    tester,
  ) async {
    await pump(
      tester,
      state: essai(const Duration(hours: -1)),
      onlinePayment: false,
    );
    expect(find.textContaining('écrivez-nous ou appelez-nous'), findsOneWidget);
  });

  testWidgets('essai échu : le gestionnaire prévient son responsable', (
    tester,
  ) async {
    await pump(
      tester,
      state: essai(const Duration(hours: -1)),
      role: OrgRole.farmOperator,
    );
    expect(find.text('Votre essai est terminé'), findsOneWidget);
    expect(find.textContaining('responsable de votre organisation'), findsOne);
    expect(find.text('Écrire sur WhatsApp'), findsNothing);
  });

  testWidgets('les derniers jours d’essai s’annoncent', (tester) async {
    await pump(tester, state: essai(const Duration(days: 2, hours: 12)));
    expect(find.text('Plus que 3 jours d’essai.'), findsOneWidget);
  });

  testWidgets('un essai qui a le temps ne dit rien', (tester) async {
    await pump(tester, state: essai(const Duration(days: 10)));
    expect(find.byType(SubscriptionBanner), findsOneWidget);
    expect(find.textContaining('essai'), findsNothing);
  });

  testWidgets('sans abonnement, rien ne se bloque, rien ne s’affiche', (
    tester,
  ) async {
    await pump(tester, state: null);
    expect(find.textContaining('abonnement'), findsNothing);
  });

  testWidgets('un abonnement échu se dit comme tel', (tester) async {
    await pump(
      tester,
      state: SubscriptionState(
        status: 'active',
        currentPeriodEnd: DateTime.now().subtract(const Duration(days: 1)),
      ),
    );
    expect(find.text('Votre abonnement est échu'), findsOneWidget);
  });

  testWidgets('un impayé prévient avant de suspendre', (tester) async {
    await pump(
      tester,
      state: SubscriptionState(
        status: 'past_due',
        currentPeriodEnd: DateTime.now().subtract(const Duration(days: 2)),
        managedByProvider: true,
      ),
    );
    expect(find.text('Le dernier paiement a été refusé'), findsOneWidget);
    expect(find.textContaining('Mettez à jour votre carte'), findsOneWidget);
    expect(find.text('Voir l’abonnement'), findsOneWidget);
  });

  testWidgets('accès offert : rien de restrictif, même avec un essai échu', (
    tester,
  ) async {
    final echu = SubscriptionState(
      status: 'trialing',
      currentPeriodEnd: DateTime.now().subtract(const Duration(days: 30)),
    );
    expect(echu.isLocked, isTrue);

    final offert = SubscriptionState.exempted(echu);
    expect(offert.isLocked, isFalse);
    expect(offert.graceEnd, isNull);

    await pump(tester, state: offert);
    expect(find.byType(WoussonNotification), findsNothing);
  });

  testWidgets('dernier jour d’essai : le gestionnaire n’a pas de bouton', (
    tester,
  ) async {
    await pump(
      tester,
      state: essai(const Duration(hours: 12)),
      role: OrgRole.farmOperator,
    );
    expect(find.text('Voir l’abonnement'), findsNothing);
  });
}
