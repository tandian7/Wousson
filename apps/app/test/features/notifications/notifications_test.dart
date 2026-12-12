import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wousson/app/providers.dart' show authUserProvider;
import 'package:wousson/app/theme/wousson_theme.dart';
import 'package:wousson/core/auth/auth_repository.dart' show AuthUser;
import 'package:wousson/core/i18n/l10n.dart';
import 'package:wousson/features/notifications/data/notifications_repository.dart';
import 'package:wousson/features/notifications/domain/app_notification.dart';
import 'package:wousson/features/notifications/presentation/notifications_providers.dart';
import 'package:wousson/features/notifications/presentation/notifications_screen.dart';
import 'package:wousson/features/profile/presentation/settings/other_panels.dart';
import 'package:wousson/l10n/generated/app_localizations.dart';

/// Depot sans reseau.
class FakeNotificationsRepository implements NotificationsRepository {
  FakeNotificationsRepository({
    this.items = const <AppNotification>[],
    this.prefs = const <NotificationPreference>[],
    this.refreshThrows = false,
  });

  List<AppNotification> items;
  final List<NotificationPreference> prefs;

  /// Simule un serveur injoignable au moment de produire les alertes.
  final bool refreshThrows;

  int refreshCalls = 0;
  final List<List<String>> marked = <List<String>>[];
  final List<(NotificationKind, NotificationChannel, bool)> written =
      <(NotificationKind, NotificationChannel, bool)>[];

  @override
  Future<int> refresh() async {
    refreshCalls++;
    if (refreshThrows) throw StateError('serveur injoignable');
    return 0;
  }

  @override
  Future<List<AppNotification>> list() async => items;

  @override
  Future<int> markRead({List<String> ids = const <String>[]}) async {
    marked.add(ids);
    items = items
        .map(
          (item) => ids.isEmpty || ids.contains(item.id)
              ? AppNotification(
                  id: item.id,
                  kind: item.kind,
                  title: item.title,
                  body: item.body,
                  occurredOn: item.occurredOn,
                  createdAt: item.createdAt,
                  readAt: DateTime.utc(2026, 8, 31),
                )
              : item,
        )
        .toList();
    return ids.isEmpty ? items.length : ids.length;
  }

  final List<List<String>> dismissed = <List<String>>[];

  /// Simule un réseau tombé au moment de supprimer.
  bool dismissThrows = false;

  @override
  Future<int> dismiss(List<String> ids) async {
    if (dismissThrows) throw StateError('serveur injoignable');
    dismissed.add(ids);
    items = items.where((item) => !ids.contains(item.id)).toList();
    return ids.length;
  }

  @override
  Future<List<NotificationPreference>> preferences() async => prefs;

  @override
  Future<void> setPreference({
    required NotificationKind kind,
    required NotificationChannel channel,
    required bool enabled,
  }) async {
    written.add((kind, channel, enabled));
  }
}

AppNotification _alert({
  required String id,
  required NotificationKind kind,
  required String title,
  bool read = false,
}) => AppNotification(
  id: id,
  kind: kind,
  title: title,
  body: 'détail de $title',
  occurredOn: DateTime.utc(2026, 8, 30),
  createdAt: DateTime.utc(2026, 8, 30, 6),
  readAt: read ? DateTime.utc(2026, 8, 30, 7) : null,
);

void main() {
  Future<void> pump(
    WidgetTester tester,
    FakeNotificationsRepository repository, {
    Widget screen = const NotificationsScreen(),
  }) async {
    tester.view
      ..physicalSize = const Size(500, 1200)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          notificationsRepositoryProvider.overrideWithValue(repository),
          // La boite appartient au compte connecte : sans compte, elle est
          // vide (voir le test « sans compte, aucune alerte »).
          authUserProvider.overrideWith(
            (ref) => Stream.value(const AuthUser(id: 'membre-1')),
          ),
        ],
        child: MaterialApp(
          locale: const Locale('fr'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: WoussonTheme.light,
          home: Scaffold(body: screen),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  group('Lecture des valeurs venues du serveur', () {
    // UN TYPE INCONNU NE SE DEVINE PAS. Une alerte qu'on ne sait pas nommer
    // ne doit pas s'afficher sous le mauvais libelle : mieux vaut qu'elle
    // disparaisse que de faire lire « rupture de stock » a la place d'autre
    // chose.
    test('un type inconnu ne se devine pas', () {
      expect(
        NotificationKind.tryParse('inventory_low'),
        NotificationKind.inventoryLow,
      );
      expect(NotificationKind.tryParse('inventaire_bas'), isNull);
      expect(NotificationKind.tryParse(null), isNull);

      expect(NotificationChannel.tryParse('in_app'), NotificationChannel.inApp);
      expect(NotificationChannel.tryParse('pigeon'), isNull);
    });

    test('les noms de transport suivent PostgreSQL au caractere pres', () {
      expect(NotificationKind.values.map((k) => k.wireName), <String>[
        'inventory_low',
        'receivable_overdue',
        'collection_missing',
      ]);
      expect(NotificationChannel.values.map((c) => c.wireName), <String>[
        'in_app',
        'email',
        'sms',
      ]);
    });

    test('seul le canal interne est en service', () {
      expect(NotificationChannel.inApp.isDelivered, isTrue);
      expect(NotificationChannel.email.isDelivered, isFalse);
      expect(NotificationChannel.sms.isDelivered, isFalse);
    });
  });

  group('La boite suit le compte connecte', () {
    // Essai du 21 novembre 2026 : apres une deconnexion, le compte suivant
    // lisait les alertes du precedent jusqu'au rechargement de la page.
    test('sans compte, aucune alerte, et rien n est lu', () async {
      final repository = FakeNotificationsRepository(
        items: <AppNotification>[
          _alert(id: 'n1', kind: NotificationKind.inventoryLow, title: 'x'),
        ],
      );
      final container = ProviderContainer(
        overrides: [
          notificationsRepositoryProvider.overrideWithValue(repository),
          authUserProvider.overrideWith((ref) => Stream.value(null)),
        ],
      );
      addTearDown(container.dispose);
      final subscription = container.listen(notificationsProvider, (_, _) {});
      addTearDown(subscription.close);
      await Future<void>.delayed(Duration.zero);

      expect(await container.read(notificationsProvider.future), isEmpty);
      expect(repository.refreshCalls, 0);
    });

    test('changer de compte relit la boite', () async {
      final repository = FakeNotificationsRepository();
      final controller = StreamController<AuthUser?>();
      final container = ProviderContainer(
        overrides: [
          notificationsRepositoryProvider.overrideWithValue(repository),
          authUserProvider.overrideWith((ref) => controller.stream),
        ],
      );
      addTearDown(() {
        container.dispose();
        controller.close();
      });
      final subscription = container.listen(notificationsProvider, (_, _) {});
      addTearDown(subscription.close);

      controller.add(const AuthUser(id: 'premier'));
      await Future<void>.delayed(Duration.zero);
      await container.read(notificationsProvider.future);
      expect(repository.refreshCalls, 1);

      controller.add(const AuthUser(id: 'second'));
      await Future<void>.delayed(Duration.zero);
      await container.read(notificationsProvider.future);
      expect(repository.refreshCalls, 2);
    });
  });

  group('La liste des alertes', () {
    testWidgets('produit avant de lire', (tester) async {
      // SANS ORDONNANCEUR DANS LA PILE, c'est le client qui declenche le
      // calcul. S'il ne le faisait pas, la liste resterait celle de la
      // derniere ouverture et une creance echue hier ne serait jamais dite.
      final repository = FakeNotificationsRepository();
      await pump(tester, repository);

      expect(repository.refreshCalls, 1);
    });

    testWidgets('un calcul en échec n’empeche pas de lire', (tester) async {
      // Mieux vaut la liste d'hier qu'un ecran d'erreur : les alertes deja
      // produites restent utiles quand le reseau tombe.
      final repository = FakeNotificationsRepository(
        refreshThrows: true,
        items: <AppNotification>[
          _alert(
            id: 'n1',
            kind: NotificationKind.inventoryLow,
            title: 'Stock bas : Aliment ponte',
          ),
        ],
      );
      await pump(tester, repository);

      expect(find.text('Stock bas : Aliment ponte'), findsOneWidget);
    });

    testWidgets('vide, elle dit ce qui sera signale', (tester) async {
      await pump(tester, FakeNotificationsRepository());

      expect(find.text('Rien à signaler'), findsOneWidget);
      // Un ecran vide qui ne mene nulle part est une impasse.
      expect(find.text('Régler mes alertes'), findsOneWidget);
    });

    testWidgets('un bouton marque toutes les alertes comme lues', (
      tester,
    ) async {
      final repository = FakeNotificationsRepository(
        items: <AppNotification>[
          _alert(
            id: 'n1',
            kind: NotificationKind.inventoryLow,
            title: 'Stock bas',
          ),
          _alert(
            id: 'n2',
            kind: NotificationKind.collectionMissing,
            title: 'Collecte non saisie',
          ),
          _alert(
            id: 'n3',
            kind: NotificationKind.collectionMissing,
            title: 'Collecte du 29',
            read: true,
          ),
        ],
      );
      await pump(tester, repository);

      expect(find.text('Tout marquer comme lu'), findsOneWidget);

      await tester.tap(find.text('Tout marquer comme lu'));
      await tester.pumpAndSettle();

      // Liste vide : le serveur marque tout ce qui reste non lu.
      expect(repository.marked, <List<String>>[<String>[]]);
      expect(find.textContaining('comme lu'), findsNothing);
    });

    testWidgets('toucher une alerte ne marque que celle-là', (tester) async {
      final repository = FakeNotificationsRepository(
        items: <AppNotification>[
          _alert(
            id: 'n1',
            kind: NotificationKind.inventoryLow,
            title: 'Stock bas',
          ),
          _alert(
            id: 'n2',
            kind: NotificationKind.collectionMissing,
            title: 'Collecte non saisie',
          ),
        ],
      );
      await pump(tester, repository);

      await tester.tap(find.text('Stock bas'));
      await tester.pumpAndSettle();

      expect(repository.marked, <List<String>>[
        <String>['n1'],
      ]);
    });

    testWidgets('une alerte se supprime, lue ou non', (tester) async {
      final repository = FakeNotificationsRepository(
        items: <AppNotification>[
          _alert(
            id: 'n1',
            kind: NotificationKind.inventoryLow,
            title: 'Stock bas',
          ),
          _alert(
            id: 'n2',
            kind: NotificationKind.collectionMissing,
            title: 'Collecte non saisie',
            read: true,
          ),
        ],
      );
      await pump(tester, repository);

      expect(find.byTooltip('Supprimer'), findsNWidgets(2));

      await tester.tap(find.byTooltip('Supprimer').first);
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Supprimer').first);
      await tester.pumpAndSettle();

      expect(repository.dismissed, <List<String>>[
        <String>['n1'],
        <String>['n2'],
      ]);
      // Supprimer n'est pas marquer : aucun appel de lecture n'est parti.
      expect(repository.marked, isEmpty);
      expect(find.text('Rien à signaler'), findsOneWidget);
    });

    testWidgets('réseau tombé : l’alerte reste, et l’écran le dit', (
      tester,
    ) async {
      final repository = FakeNotificationsRepository(
        items: <AppNotification>[
          _alert(
            id: 'n1',
            kind: NotificationKind.inventoryLow,
            title: 'Stock bas',
          ),
        ],
      )..dismissThrows = true;
      await pump(tester, repository);

      await tester.tap(find.byTooltip('Supprimer'));
      await tester.pumpAndSettle();

      expect(find.text('Stock bas'), findsOneWidget);
      expect(find.textContaining('n’a pas pu être supprimée'), findsOneWidget);
    });

    testWidgets('rien n’est marque lu à la simple ouverture', (tester) async {
      // Une liste parcourue des yeux n'est pas une liste traitee.
      final repository = FakeNotificationsRepository(
        items: <AppNotification>[
          _alert(
            id: 'n1',
            kind: NotificationKind.inventoryLow,
            title: 'Stock bas',
          ),
        ],
      );
      await pump(tester, repository);

      expect(repository.marked, isEmpty);
    });
  });

  group('La cloche', () {
    testWidgets('elle porte le compte des non lues', (tester) async {
      final repository = FakeNotificationsRepository(
        items: <AppNotification>[
          _alert(id: 'n1', kind: NotificationKind.inventoryLow, title: 'a'),
          _alert(id: 'n2', kind: NotificationKind.inventoryLow, title: 'b'),
          _alert(
            id: 'n3',
            kind: NotificationKind.inventoryLow,
            title: 'c',
            read: true,
          ),
        ],
      );
      await pump(tester, repository, screen: const NotificationBell());

      expect(find.text('2'), findsOneWidget);
    });

    testWidgets('au-delà de neuf, le nombre exact n’aide plus', (tester) async {
      final repository = FakeNotificationsRepository(
        items: <AppNotification>[
          for (var i = 0; i < 12; i++)
            _alert(
              id: 'n$i',
              kind: NotificationKind.inventoryLow,
              title: 'alerte $i',
            ),
        ],
      );
      await pump(tester, repository, screen: const NotificationBell());

      expect(find.text('9+'), findsOneWidget);
    });

    testWidgets('sans non lue, aucune pastille', (tester) async {
      final repository = FakeNotificationsRepository(
        items: <AppNotification>[
          _alert(
            id: 'n1',
            kind: NotificationKind.inventoryLow,
            title: 'a',
            read: true,
          ),
        ],
      );
      await pump(tester, repository, screen: const NotificationBell());

      expect(find.text('1'), findsNothing);
    });
  });

  group('Les réglages', () {
    NotificationPreference pref(
      NotificationKind kind,
      NotificationChannel channel, {
      bool enabled = true,
      bool concerned = true,
    }) => NotificationPreference(
      kind: kind,
      channel: channel,
      enabled: enabled,
      concerned: concerned,
    );

    // LE SERVEUR REFUSE D'ENREGISTRER UNE ALERTE ETRANGERE AU ROLE. Un
    // interrupteur qui repond par une erreur est pire que pas
    // d'interrupteur : l'ecran ne le propose donc pas.
    testWidgets('une alerte étrangère au rôle ne s’affiche pas', (
      tester,
    ) async {
      final repository = FakeNotificationsRepository(
        prefs: <NotificationPreference>[
          pref(NotificationKind.inventoryLow, NotificationChannel.inApp),
          pref(
            NotificationKind.receivableOverdue,
            NotificationChannel.inApp,
            concerned: false,
          ),
          pref(NotificationKind.collectionMissing, NotificationChannel.inApp),
        ],
      );
      await pump(tester, repository, screen: const NotificationsPanel());

      expect(find.text('Rupture de stock'), findsOneWidget);
      expect(find.text('Collecte non saisie'), findsOneWidget);
      expect(find.text('Créance en retard'), findsNothing);
    });

    // AUCUN INTERRUPTEUR POUR UN CANAL QUI N'ENVOIE RIEN. L'e-mail et le
    // SMS n'ont pas de fournisseur : les afficher ferait croire a un envoi.
    // Le panneau ne l'explique plus a l'ecran, il ne les montre pas, ce
    // qui suffit.
    testWidgets('seul le canal interne à un interrupteur', (tester) async {
      final repository = FakeNotificationsRepository(
        prefs: <NotificationPreference>[
          pref(NotificationKind.inventoryLow, NotificationChannel.inApp),
          pref(
            NotificationKind.inventoryLow,
            NotificationChannel.email,
            enabled: false,
          ),
          pref(
            NotificationKind.inventoryLow,
            NotificationChannel.sms,
            enabled: false,
          ),
        ],
      );
      await pump(tester, repository, screen: const NotificationsPanel());

      expect(find.byType(SwitchListTile), findsOneWidget);
      final fr = lookupAppLocalizations(const Locale('fr'));
      expect(find.text(NotificationChannel.email.labelIn(fr)), findsNothing);
      expect(find.text(NotificationChannel.sms.labelIn(fr)), findsNothing);
    });

    // LE PANNEAU NE PORTE QUE SES INTERRUPTEURS. Pas de bouton vers la
    // liste des alertes : la cloche de la barre haute est deja partout, et
    // un reglage qui renvoie ailleurs n'est plus un reglage.
    testWidgets('aucun renvoi vers la liste des alertes', (tester) async {
      final repository = FakeNotificationsRepository(
        prefs: <NotificationPreference>[
          pref(NotificationKind.inventoryLow, NotificationChannel.inApp),
        ],
      );
      await pump(tester, repository, screen: const NotificationsPanel());

      expect(find.text('Voir mes alertes'), findsNothing);
      expect(find.byType(SwitchListTile), findsOneWidget);
    });

    testWidgets('basculer écrit le réglage', (tester) async {
      final repository = FakeNotificationsRepository(
        prefs: <NotificationPreference>[
          pref(NotificationKind.inventoryLow, NotificationChannel.inApp),
        ],
      );
      await pump(tester, repository, screen: const NotificationsPanel());

      await tester.tap(find.byType(SwitchListTile));
      await tester.pumpAndSettle();

      expect(
        repository.written,
        <(NotificationKind, NotificationChannel, bool)>[
          (NotificationKind.inventoryLow, NotificationChannel.inApp, false),
        ],
      );
    });

    testWidgets('sans alerte concernée, l’écran le dit', (tester) async {
      final repository = FakeNotificationsRepository(
        prefs: <NotificationPreference>[
          pref(
            NotificationKind.inventoryLow,
            NotificationChannel.inApp,
            concerned: false,
          ),
        ],
      );
      await pump(tester, repository, screen: const NotificationsPanel());

      expect(
        find.text('Aucune alerte ne concerne votre rôle pour le moment.'),
        findsOneWidget,
      );
    });
  });
}
