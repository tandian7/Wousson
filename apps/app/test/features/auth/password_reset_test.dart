import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wousson/app/providers.dart';
import 'package:wousson/core/auth/auth_repository.dart';
import 'package:wousson/features/auth/presentation/password_reset_sheet.dart';

/// Le parcours « mot de passe oublie ».
///
/// LA PROPRIETE QUI COMPTE est la derniere : la reponse ne doit jamais
/// reveler si un compte existe. Sans cela, l'ecran devient un annuaire --
/// on saisit des adresses jusqu'a trouver celles qui repondent autrement.

class RecordingAuthRepository implements AuthRepository {
  RecordingAuthRepository({this.result = const PasswordResetRequested()});

  final PasswordResetResult result;
  final List<String> requested = <String>[];
  final List<String> passwords = <String>[];

  @override
  AuthUser? get currentUser => null;

  @override
  Stream<AuthUser?> get userChanges => const Stream<AuthUser?>.empty();

  @override
  Stream<void> get passwordRecoveries => const Stream<void>.empty();

  @override
  Future<SignInResult> signInWithPassword({
    required String email,
    required String password,
  }) async => const SignInRejected();

  @override
  Future<PasswordResetResult> requestPasswordReset(String email) async {
    requested.add(email);
    return result;
  }

  @override
  Future<void> updatePassword(String password) async => passwords.add(password);

  /// AUTH-1 : compte par defaut, la portee locale. Les doubles n'ont rien
  /// a simuler de plus tant qu'ils ne testent pas la reprise de controle.
  @override
  Future<void> signOutOtherSessions() async {}

  @override
  Future<void> signOut() async {}
}

void main() {
  Future<void> pumpSheet(
    WidgetTester tester,
    RecordingAuthRepository auth, {
    String email = '',
  }) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [authRepositoryProvider.overrideWithValue(auth)],
        child: MaterialApp(
          home: Scaffold(body: PasswordResetSheet(email: email)),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  group('Demande de reinitialisation', () {
    testWidgets('l adresse deja saisie est reprise', (tester) async {
      // Quelqu'un qui vient d'echouer a se connecter n'a pas a la retaper.
      final auth = RecordingAuthRepository();
      await pumpSheet(tester, auth, email: 'agent@demo.invalid');

      expect(find.text('agent@demo.invalid'), findsOneWidget);
    });

    testWidgets('une adresse vide est refusee avant tout appel', (
      tester,
    ) async {
      final auth = RecordingAuthRepository();
      await pumpSheet(tester, auth);

      await tester.tap(find.text('Envoyer le lien'));
      await tester.pumpAndSettle();

      expect(auth.requested, isEmpty);
      expect(find.text('Saisissez votre adresse.'), findsOneWidget);
    });

    testWidgets('une adresse valide part au serveur', (tester) async {
      final auth = RecordingAuthRepository();
      await pumpSheet(tester, auth, email: 'agent@demo.invalid');

      await tester.tap(find.text('Envoyer le lien'));
      await tester.pumpAndSettle();

      expect(auth.requested, <String>['agent@demo.invalid']);
      expect(find.text('Verifiez vos courriels'), findsOneWidget);
    });

    testWidgets('un quota atteint se dit, lui', (tester) async {
      // L'utilisateur doit savoir qu'il attendra, sinon il redemande dix
      // fois et aggrave la situation.
      final auth = RecordingAuthRepository(
        result: const PasswordResetUnavailable(
          'Trop de demandes en peu de temps. Reessayez dans une heure.',
        ),
      );
      await pumpSheet(tester, auth, email: 'agent@demo.invalid');

      await tester.tap(find.text('Envoyer le lien'));
      await tester.pumpAndSettle();

      expect(find.textContaining('Trop de demandes'), findsOneWidget);
      expect(
        find.text('Verifiez vos courriels'),
        findsNothing,
        reason: 'rien n est parti : ne pas laisser croire le contraire',
      );
    });
  });

  group('La reponse ne dit jamais si le compte existe', () {
    testWidgets('le message reste conditionnel', (tester) async {
      final auth = RecordingAuthRepository();
      await pumpSheet(tester, auth, email: 'inconnu@demo.invalid');

      await tester.tap(find.text('Envoyer le lien'));
      await tester.pumpAndSettle();

      // « SI un compte existe » -- jamais « un courriel a ete envoye ».
      expect(find.textContaining('Si un compte existe'), findsOneWidget);
    });

    testWidgets('aucune formulation n affirme l envoi', (tester) async {
      final auth = RecordingAuthRepository();
      await pumpSheet(tester, auth, email: 'inconnu@demo.invalid');

      await tester.tap(find.text('Envoyer le lien'));
      await tester.pumpAndSettle();

      final texts = tester
          .widgetList<Text>(find.byType(Text))
          .map((t) => t.data)
          .whereType<String>()
          .join(' ')
          .toLowerCase();

      for (final forbidden in <String>[
        'compte introuvable',
        'adresse inconnue',
        'aucun compte',
        'ce compte existe',
      ]) {
        expect(
          texts.contains(forbidden),
          isFalse,
          reason:
              '« $forbidden » transformerait cet ecran en annuaire de '
              'comptes',
        );
      }
    });
  });
}
