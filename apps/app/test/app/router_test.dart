import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:wousson/app/app.dart';
import 'package:wousson/app/providers.dart';
import 'package:wousson/app/shell/app_shell.dart';
import 'package:wousson/app/shell/web_sidebar.dart';
import 'package:wousson/core/auth/auth_repository.dart';
import 'package:wousson/core/permissions/access_scope.dart';
import 'package:wousson/core/permissions/roles.dart';
import 'package:wousson/features/auth/presentation/confirm_email_screen.dart';
import 'package:wousson/features/auth/presentation/new_password_screen.dart';
import 'package:wousson/features/auth/presentation/sign_in_screen.dart';
import 'package:wousson/features/livestock/domain/farm_population.dart';
import 'package:wousson/features/livestock/presentation/livestock_providers.dart';
import 'package:wousson/features/production/domain/egg_collection.dart';
import 'package:wousson/features/production/presentation/collection_providers.dart';

/// Depot d'authentification sans reseau.
class FakeAuthRepository implements AuthRepository {
  FakeAuthRepository(this._user);

  final AuthUser? _user;
  bool signedOut = false;

  /// Ce que le SDK emet a l ouverture d une session par lien de
  /// reinitialisation. Pilote par le test.
  final recoveries = StreamController<void>.broadcast();

  @override
  AuthUser? get currentUser => _user;

  @override
  Stream<AuthUser?> get userChanges => Stream<AuthUser?>.value(_user);

  @override
  Stream<void> get passwordRecoveries => recoveries.stream;

  @override
  Future<SignInResult> signInWithPassword({
    required String email,
    required String password,
  }) async => const SignInRejected();

  @override
  Future<PasswordResetResult> requestPasswordReset(String email) async =>
      const PasswordResetRequested();

  @override
  Future<void> updatePassword(
    String password, {
    String? currentPassword,
  }) async {}

  @override
  Future<PasswordChangeResult> changePasswordWithToken({
    required String tokenHash,
    required String password,
  }) async => const PasswordChanged();

  @override
  Future<EmailChangeRequestResult> requestEmailChange({
    required String email,
    required String currentPassword,
  }) async => EmailChangeRequested(email);

  @override
  Future<EmailChangeConfirmResult> confirmEmailChange(String tokenHash) async =>
      const EmailChangeConfirmed(null);

  /// AUTH-1 : les doubles n'ont rien a simuler de plus tant qu'ils ne
  /// testent pas la reprise de controle.
  @override
  Future<void> signOutOtherSessions() async {}

  @override
  Future<void> signOut() async => signedOut = true;

  /// Ferme le flux en fin de scenario.
  void dispose() => recoveries.close();
}

const _user = AuthUser(id: 'user-1', email: 'agent@test.invalid');
const _farmA = 'farm-a';

/// Perimetre impose directement.
///
/// C'est legitime dans un test de widget : on verifie ici la navigation,
/// pas la resolution du perimetre. Cette derniere est verifiee contre le
/// serveur reel par `test/e2e/` et `supabase/tests/e2e.mjs`.
AccessScope stubScopeFor(
  OrgRole role, {
  MemberStatus status = MemberStatus.active,
}) {
  return AccessScope(
    userId: _user.id,
    organizationId: 'org-a',
    role: role,
    status: status,
    farmIds: const <String>{_farmA},
  );
}

const _stubPlatformScope = AccessScope.platform(userId: 'staff-1');

void main() {
  /// Monte l'application avec une session et un perimetre imposes.
  Future<FakeAuthRepository> pumpApp(
    WidgetTester tester, {
    AuthUser? user,
    AccessScope? scope,
    Size size = const Size(390, 844),
  }) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final auth = FakeAuthRepository(user);
    addTearDown(auth.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authRepositoryProvider.overrideWithValue(auth),
          authUserProvider.overrideWith((ref) => Stream<AuthUser?>.value(user)),
          accessScopeProvider.overrideWith(
            (ref) async => scope ?? const AccessScope.signedOut(),
          ),
          // L'ecran d'accueil de l'agent est la Collecte, qui lit Supabase :
          // des appels reseau reels, que `pumpAndSettle` attendrait
          // indefiniment. Ce fichier teste la NAVIGATION, pas le contenu
          // des ecrans.
          farmPopulationProvider.overrideWith(
            (ref, farmId) async =>
                FarmPopulation(farmId: farmId, currentCount: 0),
          ),
          recentCollectionsProvider.overrideWith(
            (ref, farmId) async => const <EggCollection>[],
          ),
          todayCollectionProvider.overrideWith((ref, farmId) async => null),
        ],
        child: const WoussonApp(),
      ),
    );
    await tester.pumpAndSettle();
    return auth;
  }

  /// Largeur du rail lateral : au-dessus de 900 px, en dessous de 1200.
  ///
  /// C'est la fenetre ou la navigation reste une liste d'onglets. Au-dela,
  /// la sidebar groupee prend le relais et n'affiche plus des onglets mais
  /// la carte du produit -- voir ADR-007.
  const railSize = Size(1000, 900);

  /// Libelles des onglets reellement affiches, dans l'ordre.
  List<String> renderedTabs(WidgetTester tester) {
    final rail = find.byType(NavigationRail);
    if (rail.evaluate().isNotEmpty) {
      return tester
          .widget<NavigationRail>(rail)
          .destinations
          .map((d) => (d.label as Text).data!)
          .toList();
    }
    return tester
        .widget<NavigationBar>(find.byType(NavigationBar))
        .destinations
        .map((d) => (d as NavigationDestination).label)
        .toList();
  }

  group('Session', () {
    testWidgets('sans session, l ecran de connexion est affiche', (
      tester,
    ) async {
      await pumpApp(tester);
      expect(find.byType(SignInScreen), findsOneWidget);
      expect(find.text('Se connecter'), findsOneWidget);
    });

    testWidgets('un membre suspendu n atteint aucune fonctionnalite', (
      tester,
    ) async {
      await pumpApp(
        tester,
        user: _user,
        scope: stubScopeFor(
          OrgRole.farmManager,
          status: MemberStatus.suspended,
        ),
      );

      expect(find.text('Aucun acces'), findsOneWidget);
      expect(find.byType(NavigationBar), findsNothing);
    });
  });

  group('Onglets par role', () {
    // Le tableau de l'ADR-005, verifie a l'ecran et non sur le papier.
    final layouts = <(String, AccessScope, List<String>)>[
      (
        'Agent terrain',
        stubScopeFor(OrgRole.fieldAgent),
        <String>['Collecte', 'Aliment', 'Historique', 'Compte'],
      ),
      (
        'Gestionnaire ferme',
        stubScopeFor(OrgRole.farmOperator),
        <String>['Stocks', 'Ventes', 'Depenses', 'Compte'],
      ),
      (
        'Responsable ferme',
        stubScopeFor(OrgRole.farmManager),
        <String>['Effectif', 'Finances', 'Production', 'Compte'],
      ),
      (
        'Admin Wousson',
        _stubPlatformScope,
        <String>['Clients', 'Fermes', 'Support', 'Paiement', 'Compte'],
      ),
    ];

    for (final (label, scope, expected) in layouts) {
      testWidgets('$label : ${expected.join(', ')}', (tester) async {
        await pumpApp(
          tester,
          user: _user,
          scope: scope,
          size: const Size(1000, 900),
        );

        expect(tester.takeException(), isNull);
        expect(
          renderedTabs(tester),
          expected,
          reason: 'les onglets et leur ordre sont fixes par l ADR-005',
        );
      });
    }
  });

  group('Ecran d entree par role', () {
    // « Ce que chaque role voit a l'ouverture. » L'accueil est le premier
    // onglet de la disposition : aucun test de role n'intervient dans ce
    // calcul, il decoule de l'ordre du tableau.
    final entries = <(String, AccessScope, String)>[
      ('Admin Wousson', _stubPlatformScope, 'Clients'),
      ('Responsable ferme', stubScopeFor(OrgRole.farmManager), 'Effectif'),
      // Stocks depuis que « Activite » a ete retire : cet ecran repetait ce
      // que la cloche des notifications signale deja.
      ('Gestionnaire ferme', stubScopeFor(OrgRole.farmOperator), 'Stocks'),
      ('Agent terrain', stubScopeFor(OrgRole.fieldAgent), 'Collecte'),
    ];

    for (final (label, scope, entryScreen) in entries) {
      testWidgets('$label ouvre sur « $entryScreen »', (tester) async {
        await pumpApp(
          tester,
          user: _user,
          scope: scope,
          size: const Size(1000, 900),
        );

        expect(renderedTabs(tester).first, entryScreen);
      });
    }

    testWidgets('l agent terrain n ouvre pas sur un tableau de bord', (
      tester,
    ) async {
      await pumpApp(
        tester,
        user: _user,
        scope: stubScopeFor(OrgRole.fieldAgent),
        size: const Size(1000, 900),
      );

      expect(
        find.text('Accueil'),
        findsNothing,
        reason: 'sa journee a une seule chose a produire',
      );
    });
  });

  group('Ce qu un role ne voit pas', () {
    testWidgets('un agent terrain n a aucune entree financiere', (
      tester,
    ) async {
      await pumpApp(
        tester,
        user: _user,
        scope: stubScopeFor(OrgRole.fieldAgent),
        size: const Size(1000, 900),
      );

      for (final absent in <String>[
        'Finances',
        'Ventes',
        'Depenses',
        'Utilisateurs',
        'Clients',
      ]) {
        expect(find.text(absent), findsNothing, reason: 'interdit a l agent');
      }
    });

    testWidgets('un gestionnaire ne gere pas les utilisateurs', (tester) async {
      await pumpApp(
        tester,
        user: _user,
        scope: stubScopeFor(OrgRole.farmOperator),
        size: const Size(1000, 900),
      );

      expect(find.text('Utilisateurs'), findsNothing);
      expect(find.text('Clients'), findsNothing);
    });

    testWidgets('la plateforme ne voit aucune donnee d exploitation', (
      tester,
    ) async {
      await pumpApp(
        tester,
        user: _user,
        scope: _stubPlatformScope,
        size: const Size(1000, 900),
      );

      for (final absent in <String>[
        'Accueil',
        'Production',
        'Cheptel',
        'Stocks',
        'Collecte',
        'Ventes',
        'Depenses',
        'Finances',
      ]) {
        expect(
          find.text(absent),
          findsNothing,
          reason: 'ADR-004 : aucune donnee d exploitation pour la plateforme',
        );
      }
    });
  });

  group('Mise en page responsive', () {
    testWidgets('mobile : navigation basse', (tester) async {
      await pumpApp(
        tester,
        user: _user,
        scope: stubScopeFor(OrgRole.farmManager),
        size: const Size(390, 844),
      );

      expect(find.byType(NavigationBar), findsOneWidget);
      expect(find.byType(NavigationRail), findsNothing);
    });

    testWidgets('un telephone large reste en navigation basse', (tester) async {
      // 800 px : sous le seuil de 900. Une tablette en portrait n'a pas
      // assez de largeur pour un rail plus du contenu.
      await pumpApp(
        tester,
        user: _user,
        scope: stubScopeFor(OrgRole.farmManager),
        size: const Size(800, 1000),
      );

      expect(find.byType(NavigationBar), findsOneWidget);
      expect(find.byType(WebSidebar), findsNothing);
    });

    testWidgets('intermediaire : rail compact', (tester) async {
      await pumpApp(
        tester,
        user: _user,
        scope: stubScopeFor(OrgRole.farmManager),
        size: railSize,
      );

      final rail = tester.widget<NavigationRail>(find.byType(NavigationRail));
      expect(rail.extended, isFalse);
      expect(find.byType(NavigationBar), findsNothing);
      expect(find.byType(WebSidebar), findsNothing);
    });

    testWidgets('grand ecran : sidebar groupee', (tester) async {
      // 1400 px : la sidebar remplace les onglets. Ce n'est pas la meme
      // navigation, et c'est delibere -- ADR-007.
      await pumpApp(
        tester,
        user: _user,
        scope: stubScopeFor(OrgRole.farmManager),
        size: const Size(1400, 900),
      );

      expect(find.byType(WebSidebar), findsOneWidget);
      expect(find.byType(NavigationBar), findsNothing);
      expect(find.byType(NavigationRail), findsNothing);
    });

    testWidgets('la sidebar montre les domaines metier', (tester) async {
      await pumpApp(
        tester,
        user: _user,
        scope: stubScopeFor(OrgRole.farmManager),
        size: const Size(1400, 900),
      );

      for (final label in <String>['CHEPTEL', 'PRODUCTION', 'FINANCES']) {
        expect(find.text(label), findsOneWidget);
      }
    });

    testWidgets('un agent terrain n a pas de groupe Finances', (tester) async {
      // Meme filtrage que sur telephone : `access.can(...)`, et rien
      // d'autre. Il n'y a pas de permissions propres au Web.
      await pumpApp(
        tester,
        user: _user,
        scope: stubScopeFor(OrgRole.fieldAgent),
        size: const Size(1400, 900),
      );

      expect(find.byType(WebSidebar), findsOneWidget);
      expect(find.text('FINANCES'), findsNothing);
      expect(find.text('PLATEFORME'), findsNothing);
      expect(find.text('PRODUCTION'), findsOneWidget);
    });

    testWidgets('la barre d onglets ne change pas avec la taille', (
      tester,
    ) async {
      // On compte les onglets offerts, pas le texte rendu : en mode rail
      // les libelles sont masques. Ce qui doit rester constant, c'est ce a
      // quoi l'utilisateur a acces.
      //
      // La sidebar est exclue de ce comptage : elle n'affiche PAS des
      // onglets mais la carte du produit. Que le meme role atteigne les
      // memes ecrans a toutes les largeurs est verifie ailleurs, dans
      // `navigation_layout_test.dart`, qui compare les surfaces completes.
      final counts = <int>[];
      for (final size in <Size>[const Size(390, 844), railSize]) {
        await pumpApp(
          tester,
          user: _user,
          scope: stubScopeFor(OrgRole.farmOperator),
          size: size,
        );
        counts.add(renderedTabs(tester).length);
      }

      expect(
        counts.toSet(),
        hasLength(1),
        reason:
            'seule la presentation change avec la taille, jamais le metier. '
            'Onglets comptes : $counts',
      );
      expect(counts.first, 4);
    });
  });
  group('Liens de courriel', () {
    // L ECRAN REELLEMENT VU EN PRODUCTION. Supabase ramene sur la racine,
    // avec la raison en parametres. Sans route pour cette adresse,
    // go_router affichait « no routes for location » et l adresse brute.
    testWidgets('un lien expire explique, il ne montre pas une exception', (
      tester,
    ) async {
      await pumpApp(tester);

      GoRouter.of(tester.element(find.byType(SignInScreen))).go(
        '/?error=access_denied&error_code=otp_expired'
        '&error_description=Email+link+is+invalid+or+has+expired',
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.byType(SignInScreen), findsOneWidget);
      expect(find.textContaining('Ce lien a expire'), findsOneWidget);
      expect(find.textContaining('no routes for location'), findsNothing);
    });

    testWidgets('la racine seule mene a la connexion', (tester) async {
      await pumpApp(tester);

      GoRouter.of(tester.element(find.byType(SignInScreen))).go('/');
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.byType(SignInScreen), findsOneWidget);
    });

    testWidgets('une adresse inconnue reste une page de Wousson', (
      tester,
    ) async {
      // Session ouverte : sans elle, toute adresse inconnue est ramenee a
      // la connexion et l ecran d erreur ne s atteint pas.
      await pumpApp(
        tester,
        user: _user,
        scope: stubScopeFor(OrgRole.farmManager),
        size: railSize,
      );

      GoRouter.of(
        tester.element(find.byType(AppShell)),
      ).go('/page-qui-n-existe-pas');
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('Adresse inconnue'), findsOneWidget);
    });
  });
  group('Session ouverte par un lien de reinitialisation', () {
    // Le porteur du lien ne connait pas son mot de passe. Une session
    // ordinaire le menerait a son accueil, ou le seul ecran de changement
    // exige l ancien : une impasse.
    testWidgets('elle mene au choix du mot de passe, pas a l accueil', (
      tester,
    ) async {
      final auth = await pumpApp(
        tester,
        user: _user,
        scope: stubScopeFor(OrgRole.farmManager),
        size: railSize,
      );
      expect(find.byType(NewPasswordScreen), findsNothing);

      auth.recoveries.add(null);
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.byType(NewPasswordScreen), findsOneWidget);
    });

    testWidgets('aucun autre ecran ne s atteint tant qu il n a pas change', (
      tester,
    ) async {
      final auth = await pumpApp(
        tester,
        user: _user,
        scope: stubScopeFor(OrgRole.farmManager),
        size: railSize,
      );
      auth.recoveries.add(null);
      await tester.pumpAndSettle();

      GoRouter.of(
        tester.element(find.byType(NewPasswordScreen)),
      ).go('/livestock');
      await tester.pumpAndSettle();

      expect(find.byType(NewPasswordScreen), findsOneWidget);
    });
  });

  group('Lien de reinitialisation, sans aucune session', () {
    /// Ouvre l'adresse du courriel sur une application deconnectee.
    Future<NewPasswordScreen?> ouvrir(
      WidgetTester tester,
      String adresse,
    ) async {
      await pumpApp(tester, size: railSize);
      await tester.pumpAndSettle();

      GoRouter.of(tester.element(find.byType(SignInScreen))).go(adresse);
      await tester.pumpAndSettle();

      final ecran = find.byType(NewPasswordScreen);
      return ecran.evaluate().isEmpty
          ? null
          : tester.widget<NewPasswordScreen>(ecran);
    }

    testWidgets('le lien complet ouvre le choix du mot de passe', (
      tester,
    ) async {
      final ecran = await ouvrir(
        tester,
        '/reset-password?token_hash=condensat-abc&type=recovery',
      );

      expect(tester.takeException(), isNull);
      expect(ecran, isNotNull);
      expect(ecran!.tokenHash, 'condensat-abc');
      // Le formulaire s ouvre : sans session, et sans rien attendre.
      expect(find.byType(TextFormField), findsNWidgets(2));
    });

    testWidgets('un lien sans type ne porte aucun jeton', (tester) async {
      final ecran = await ouvrir(
        tester,
        '/reset-password?token_hash=condensat-abc',
      );

      expect(ecran, isNotNull);
      expect(
        ecran!.tokenHash,
        isNull,
        reason:
            'un condensat dont on ignore ce qu il ouvre ne doit pas etre '
            'envoye comme jeton de recuperation',
      );
      expect(find.textContaining('a expire'), findsOneWidget);
    });

    testWidgets('un type autre que recovery ne porte aucun jeton', (
      tester,
    ) async {
      final ecran = await ouvrir(
        tester,
        '/reset-password?token_hash=condensat-abc&type=email_change',
      );

      expect(ecran, isNotNull);
      expect(ecran!.tokenHash, isNull);
      expect(find.byType(TextFormField), findsNothing);
    });

    testWidgets('le clic sur le lien n ouvre aucune session', (tester) async {
      await ouvrir(
        tester,
        '/reset-password?token_hash=condensat-abc&type=recovery',
      );

      // L application est restee deconnectee : ni coquille, ni navigation.
      expect(find.byType(AppShell), findsNothing);
      expect(find.byType(NewPasswordScreen), findsOneWidget);
    });
  });

  group('Lien de confirmation d un changement d adresse', () {
    /// Ouvre l'adresse du courriel, avec ou sans session.
    ///
    /// LE LIEN ARRIVE DANS LA NOUVELLE BOITE, souvent sur un appareil qui
    /// n'a jamais vu ce compte. Les deux cas doivent mener au meme ecran.
    Future<ConfirmEmailScreen?> ouvrir(
      WidgetTester tester,
      String adresse, {
      AuthUser? user,
      AccessScope? scope,
    }) async {
      await pumpApp(tester, user: user, scope: scope, size: railSize);
      await tester.pumpAndSettle();

      final depart = user == null
          ? find.byType(SignInScreen)
          : find.byType(AppShell);
      GoRouter.of(tester.element(depart)).go(adresse);
      await tester.pumpAndSettle();

      final ecran = find.byType(ConfirmEmailScreen);
      return ecran.evaluate().isEmpty
          ? null
          : tester.widget<ConfirmEmailScreen>(ecran);
    }

    testWidgets('le lien complet ouvre la confirmation, sans session', (
      tester,
    ) async {
      final ecran = await ouvrir(
        tester,
        '/confirm-email?token_hash=condensat-abc&type=email_change',
      );

      expect(tester.takeException(), isNull);
      expect(ecran, isNotNull);
      expect(ecran!.tokenHash, 'condensat-abc');

      // L'application est restee deconnectee : ni coquille, ni navigation.
      expect(find.byType(AppShell), findsNothing);
    });

    testWidgets('une session en cours ne detourne pas vers l accueil', (
      tester,
    ) async {
      final ecran = await ouvrir(
        tester,
        '/confirm-email?token_hash=condensat-abc&type=email_change',
        user: _user,
        scope: stubScopeFor(OrgRole.farmManager),
      );

      // Sans exemption, le routeur renvoyait le connecte a son accueil et
      // rien ne confirmait jamais.
      expect(ecran, isNotNull);
      expect(ecran!.tokenHash, 'condensat-abc');
    });

    testWidgets('un type autre que email_change ne porte aucun jeton', (
      tester,
    ) async {
      final ecran = await ouvrir(
        tester,
        '/confirm-email?token_hash=condensat-abc&type=recovery',
      );

      expect(ecran, isNotNull);
      expect(
        ecran!.tokenHash,
        isNull,
        reason:
            'un condensat dont on ignore ce qu il ouvre ne doit pas etre '
            'envoye comme jeton de changement d adresse',
      );
      expect(find.textContaining('Lien invalide'), findsOneWidget);
    });

    testWidgets('un lien sans jeton annonce un lien invalide', (tester) async {
      final ecran = await ouvrir(tester, '/confirm-email');

      expect(ecran, isNotNull);
      expect(ecran!.tokenHash, isNull);
      expect(find.textContaining('Lien invalide'), findsOneWidget);
    });
  });
}
