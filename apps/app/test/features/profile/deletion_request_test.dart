import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wousson/app/providers.dart';
import 'package:wousson/app/theme/wousson_theme.dart';
import 'package:wousson/core/auth/auth_repository.dart';
import 'package:wousson/core/permissions/access_control.dart';
import 'package:wousson/core/permissions/access_scope.dart';
import 'package:wousson/core/permissions/roles.dart';
import 'package:wousson/features/profile/data/account_deletion_repository.dart';
import 'package:wousson/features/profile/data/organization_deletion_repository.dart';
import 'package:wousson/features/profile/domain/deletion_request.dart';
import 'package:wousson/features/profile/presentation/deletion_banner.dart';
import 'package:wousson/features/profile/presentation/settings/account_deletion_section.dart';
import 'package:wousson/features/profile/presentation/settings/deletion_section.dart';
import 'package:wousson/l10n/generated/app_localizations.dart';

/// La suppression se demande, avec le mot de passe, et s'annule (ADR-026).
void main() {
  Future<_Deletions> pump(
    WidgetTester tester, {
    required Widget child,
    OrgRole role = OrgRole.farmManager,
    _Deletions? repository,
    _Accounts? accounts,
    _Auth? auth,
  }) async {
    final deletions = repository ?? _Deletions();
    tester.view.physicalSize = const Size(900, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          organizationDeletionRepositoryProvider.overrideWithValue(deletions),
          accountDeletionRepositoryProvider.overrideWithValue(
            accounts ?? _Accounts(const AccountDeleted()),
          ),
          authRepositoryProvider.overrideWithValue(auth ?? _Auth()),
          deletionRequestProvider.overrideWith((ref) => deletions.status()),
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
          theme: WoussonTheme.light,
          home: Scaffold(body: SingleChildScrollView(child: child)),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return deletions;
  }

  group('Le réglage', () {
    testWidgets('le gestionnaire ne voit pas le geste', (tester) async {
      await pump(
        tester,
        child: const DeletionSection(),
        role: OrgRole.farmOperator,
      );
      expect(find.text('Demander la suppression'), findsNothing);
    });

    testWidgets('rien ne part sans mot de passe', (tester) async {
      final deletions = await pump(tester, child: const DeletionSection());

      expect(
        find.text('Après votre demande, vous gardez 30 jours pour l’annuler.'),
        findsOneWidget,
      );
      await tester.tap(find.text('Demander la suppression'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Confirmer la demande'));
      await tester.pumpAndSettle();

      expect(deletions.passwords, isEmpty);
    });

    testWidgets('le mot de passe part avec la demande, et la date s’affiche', (
      tester,
    ) async {
      final deletions = await pump(tester, child: const DeletionSection());

      await tester.tap(find.text('Demander la suppression'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'secret');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Confirmer la demande'));
      await tester.pumpAndSettle();

      expect(deletions.passwords, <String>['secret']);
      expect(find.textContaining('sera effacée à partir du'), findsOneWidget);
      expect(find.text('Annuler la demande'), findsOneWidget);
    });

    testWidgets('un mot de passe refusé se dit sous le champ, sans demande', (
      tester,
    ) async {
      final deletions = await pump(
        tester,
        child: const DeletionSection(),
        repository: _Deletions(answer: const DeletionPasswordRefused()),
      );

      await tester.tap(find.text('Demander la suppression'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'faux');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Confirmer la demande'));
      await tester.pumpAndSettle();

      expect(find.text('Mot de passe incorrect.'), findsOneWidget);
      expect(deletions.pending, isFalse);
      expect(find.text('Annuler la demande'), findsNothing);
    });

    testWidgets('sans réseau, l’écran le dit et ne prétend rien', (
      tester,
    ) async {
      await pump(
        tester,
        child: const DeletionSection(),
        repository: _Deletions(
          answer: const DeletionRequestUnavailable(
            'La demande n’a pas pu être envoyée.',
          ),
        ),
      );

      await tester.tap(find.text('Demander la suppression'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'secret');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Confirmer la demande'));
      await tester.pumpAndSettle();

      expect(find.text('La demande n’a pas pu être envoyée.'), findsOneWidget);
      expect(find.textContaining('sera effacée'), findsNothing);
    });

    testWidgets('une demande en cours s’annule', (tester) async {
      final deletions = await pump(
        tester,
        child: const DeletionSection(),
        repository: _Deletions(pending: true),
      );

      expect(find.text('Demander la suppression'), findsNothing);
      await tester.tap(find.text('Annuler la demande'));
      await tester.pumpAndSettle();

      expect(deletions.pending, isFalse);
      expect(
        find.text('La demande de suppression est annulée.'),
        findsOneWidget,
      );
      expect(find.text('Demander la suppression'), findsOneWidget);
    });

    testWidgets('un état illisible ne propose aucun geste', (tester) async {
      await pump(
        tester,
        child: const DeletionSection(),
        repository: _Deletions(unreadable: true),
      );

      expect(find.text('Demander la suppression'), findsNothing);
      expect(find.text('Annuler la demande'), findsNothing);
      expect(find.text('Réessayer'), findsOneWidget);
    });
  });

  group('Le bandeau', () {
    testWidgets('sans demande, il ne dit rien', (tester) async {
      await pump(tester, child: const DeletionBanner());
      expect(find.byType(Text), findsNothing);
    });

    testWidgets('le responsable est renvoyé à sa demande', (tester) async {
      await pump(
        tester,
        child: const DeletionBanner(),
        repository: _Deletions(pending: true),
      );
      expect(
        find.text('Suppression de l’organisation demandée'),
        findsOneWidget,
      );
      expect(find.textContaining('Vous pouvez encore annuler'), findsOneWidget);
      expect(find.text('Voir la demande'), findsOneWidget);
    });

    testWidgets('le gestionnaire sait qui peut annuler', (tester) async {
      await pump(
        tester,
        child: const DeletionBanner(),
        role: OrgRole.farmOperator,
        repository: _Deletions(pending: true),
      );
      expect(
        find.textContaining('Seul le responsable peut annuler'),
        findsOneWidget,
      );
      expect(find.text('Voir la demande'), findsNothing);
    });
  });

  group('Mon compte (ADR-039)', () {
    Future<void> confirm(WidgetTester tester, String password) async {
      await tester.tap(find.text('Supprimer mon compte').last);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), password);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Supprimer définitivement'));
      await tester.pumpAndSettle();
    }

    testWidgets('l’écran dit ce qui reste avant le geste', (tester) async {
      await pump(
        tester,
        child: const AccountDeletionSection(),
        role: OrgRole.farmOperator,
      );
      expect(
        find.textContaining('Votre nom reste sur les saisies'),
        findsOneWidget,
      );
      expect(find.text('Supprimer définitivement'), findsNothing);
    });

    testWidgets('le compte fermé, l’appareil se déconnecte', (tester) async {
      final accounts = _Accounts(const AccountDeleted());
      final auth = _Auth();
      await pump(
        tester,
        child: const AccountDeletionSection(),
        role: OrgRole.farmOperator,
        accounts: accounts,
        auth: auth,
      );

      await confirm(tester, 'secret');

      expect(accounts.passwords, <String>['secret']);
      expect(auth.signedOut, isTrue);
    });

    testWidgets('un mot de passe refusé ne déconnecte personne', (
      tester,
    ) async {
      final auth = _Auth();
      await pump(
        tester,
        child: const AccountDeletionSection(),
        role: OrgRole.farmOperator,
        accounts: _Accounts(const AccountDeletionPasswordRefused()),
        auth: auth,
      );

      await confirm(tester, 'faux');

      expect(find.text('Mot de passe incorrect.'), findsOneWidget);
      expect(auth.signedOut, isFalse);
    });

    testWidgets('le dernier responsable lit quoi faire, et reste connecté', (
      tester,
    ) async {
      const refus =
          'dernier responsable actif : demandez la suppression de '
          'l’organisation, ou nommez d’abord un autre responsable';
      final auth = _Auth();
      await pump(
        tester,
        child: const AccountDeletionSection(),
        accounts: _Accounts(const AccountDeletionUnavailable(refus)),
        auth: auth,
      );

      await confirm(tester, 'secret');

      expect(find.text(refus), findsOneWidget);
      expect(auth.signedOut, isFalse);
    });
  });

  test('l’échéance se lit à l’heure de l’appareil', () {
    final request = DeletionRequest.fromJson(<String, Object?>{
      'requested_at': '2026-11-13T09:00:00+00:00',
      'effective_at': '2026-12-13T09:00:00+00:00',
      'delay_days': 30,
    });
    expect(request.isPending, isTrue);
    expect(request.effectiveAt, DateTime.utc(2026, 12, 13, 9).toLocal());
    expect(request.delayDays, 30);

    final aucune = DeletionRequest.fromJson(<String, Object?>{
      'requested_at': null,
      'effective_at': null,
      'delay_days': 30,
    });
    expect(aucune.isPending, isFalse);
  });
}

class _Accounts implements AccountDeletionRepository {
  _Accounts(this.answer);

  final AccountDeletionResult answer;
  final List<String> passwords = <String>[];

  @override
  Future<AccountDeletionResult> deleteOwnAccount(String password) async {
    passwords.add(password);
    return answer;
  }
}

class _Auth implements AuthRepository {
  bool signedOut = false;

  @override
  Future<void> signOut() async => signedOut = true;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Deletions implements OrganizationDeletionRepository {
  _Deletions({this.pending = false, this.answer, this.unreadable = false});

  bool pending;
  final bool unreadable;

  /// La réponse à la demande. `null` : elle aboutit.
  final DeletionRequestResult? answer;

  final List<String> passwords = <String>[];

  DeletionRequest get _state => pending
      ? DeletionRequest(
          requestedAt: DateTime(2026, 11, 13, 10),
          effectiveAt: DateTime(2026, 12, 13, 10),
          delayDays: 30,
        )
      : const DeletionRequest(delayDays: 30);

  @override
  Future<DeletionRequest> status() async {
    if (unreadable) throw Exception('réseau');
    return _state;
  }

  @override
  Future<DeletionRequestResult> request(String password) async {
    passwords.add(password);
    if (answer != null) return answer!;
    pending = true;
    return DeletionRequested(_state);
  }

  @override
  Future<DeletionRequest> cancel() async {
    pending = false;
    return _state;
  }
}
