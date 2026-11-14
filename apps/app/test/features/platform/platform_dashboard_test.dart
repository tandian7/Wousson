import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wousson/app/theme/wousson_theme.dart';
import 'package:wousson/features/platform/domain/platform_dashboard.dart';
import 'package:wousson/features/platform/presentation/platform_dashboard_screen.dart';
import 'package:wousson/l10n/generated/app_localizations.dart';

/// Ce que `platform_dashboard()` rend, tel que PostgREST le transmet.
Map<String, Object?> _payload({bool withRevenue = true}) => <String, Object?>{
  'customers': <String, Object?>{
    'total': 14,
    'new_30d': 3,
    'new_previous_30d': 5,
    'activated': 9,
    'active_7d': 6,
    'active_30d': 8,
    'paying': 4,
    'farms': 17,
    'members': 31,
  },
  'subscriptions': <String, Object?>{
    'trialing': 5,
    'active': 4,
    'past_due': 1,
    'locked': 2,
    'none': 0,
    'trials_ending_7d': 2,
    'cancelling': 1,
  },
  'revenue': withRevenue
      ? <Object?>[
          <String, Object?>{
            'currency': 'EUR',
            'total': 1234.5,
            'payments': 12,
            'this_month': 88,
            'last_month': 66,
            'mrr': 88,
          },
        ]
      : <Object?>[],
  'refunds': withRevenue ? 1 : 0,
  'months': <Object?>[
    for (var month = 1; month <= 12; month++)
      <String, Object?>{
        'month': '2026-${month.toString().padLeft(2, '0')}',
        'signups': month == 11 ? 3 : 0,
        'revenue': month == 11
            ? <String, Object?>{'EUR': 88}
            : <String, Object?>{},
      },
  ],
  'usage_30d': <String, Object?>{
    'collections': 120,
    'livestock_events': 7,
    'inventory_movements': 40,
    'sales': 22,
    'expenses': 15,
  },
  'recent_payments': withRevenue
      ? <Object?>[
          <String, Object?>{
            'organization': 'Ferme Alpha',
            'amount': 22,
            'currency': 'EUR',
            'provider': 'stripe',
            'settled_at': '2026-11-12T08:00:00Z',
          },
        ]
      : <Object?>[],
};

void main() {
  group('Lecture de ce que le serveur rend', () {
    test('chaque compteur arrive à sa place', () {
      final dashboard = PlatformDashboard.fromJson(_payload());

      expect(dashboard.customers.total, 14);
      expect(dashboard.customers.newPrevious30d, 5);
      expect(dashboard.subscriptions.pastDue, 1);
      expect(dashboard.subscriptions.trialsEnding7d, 2);
      expect(dashboard.revenue.single.currency, 'EUR');
      expect(dashboard.revenue.single.total, 1234.5);
      expect(dashboard.months, hasLength(12));
      expect(dashboard.months[10].month, DateTime(2026, 11));
      expect(dashboard.months[10].revenue['EUR'], 88);
      // Un mois sans règlement existe et vaut zéro.
      expect(dashboard.months.first.revenue, isEmpty);
      expect(dashboard.usage.inventoryMovements, 40);
      expect(dashboard.recentPayments.single.organization, 'Ferme Alpha');
    });

    test('un champ absent vaut zéro, il ne fait pas tomber l’écran', () {
      final dashboard = PlatformDashboard.fromJson(const <String, Object?>{});

      expect(dashboard.customers.total, 0);
      expect(dashboard.revenue, isEmpty);
      expect(dashboard.months, isEmpty);
      expect(dashboard.recentPayments, isEmpty);
    });

    test('un montant transmis en texte reste un montant', () {
      final revenue = CurrencyRevenue.fromJson(const <String, Object?>{
        'currency': 'EUR',
        'total': '1234.50',
      });

      expect(revenue.total, 1234.5);
    });
  });

  group('Écran', () {
    Future<void> pump(
      WidgetTester tester,
      PlatformDashboard dashboard, {
      Size size = const Size(500, 3200),
    }) async {
      tester.view
        ..physicalSize = size
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            platformDashboardProvider.overrideWith((ref) async => dashboard),
          ],
          child: MaterialApp(
            locale: const Locale('fr'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            theme: WoussonTheme.light,
            home: const Scaffold(body: PlatformDashboardScreen()),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('clients, abonnements, ventes et usage sur un téléphone', (
      tester,
    ) async {
      await pump(tester, PlatformDashboard.fromJson(_payload()));

      expect(tester.takeException(), isNull);
      for (final title in <String>[
        'Clients',
        'Abonnements',
        'Ventes en EUR',
        'Inscriptions sur douze mois',
        'Usage sur 30 jours',
        'Derniers règlements',
      ]) {
        expect(find.text(title), findsOneWidget, reason: title);
      }
      expect(find.text('Ferme Alpha'), findsOneWidget);
      // Jamais un montant nu : la devise accompagne chaque chiffre.
      expect(find.text('22,00 EUR'), findsOneWidget);
      expect(find.textContaining('remboursé'), findsOneWidget);
    });

    testWidgets('sans règlement, l’écran le dit au lieu d’afficher zéro', (
      tester,
    ) async {
      await pump(
        tester,
        PlatformDashboard.fromJson(_payload(withRevenue: false)),
      );

      expect(tester.takeException(), isNull);
      expect(find.textContaining('Aucun règlement'), findsOneWidget);
      expect(find.text('Derniers règlements'), findsNothing);
      expect(find.textContaining('remboursé'), findsNothing);
    });

    testWidgets('sur grand écran, rien ne déborde', (tester) async {
      await pump(
        tester,
        PlatformDashboard.fromJson(_payload()),
        size: const Size(1400, 2400),
      );

      expect(tester.takeException(), isNull);
    });
  });
}
