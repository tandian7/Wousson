import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wousson/app/providers.dart';
import 'package:wousson/core/auth/auth_repository.dart';
import 'package:wousson/features/auth/presentation/new_password_screen.dart';
import 'package:wousson/features/auth/presentation/password_reset_sheet.dart';
import 'package:wousson/l10n/generated/app_localizations.dart';

/// Le parcours « mot de passe oublie ».
///
/// LA PROPRIETE QUI COMPTE est la derniere : la reponse ne doit jamais
/// reveler si un compte existe. Sans cela, l'ecran devient un annuaire,
/// on saisit des adresses jusqu'a trouver celles qui repondent autrement.

class RecordingAuthRepository implements AuthRepository {
  RecordingAuthRepository({
    this.result = const PasswordResetRequested(),
    this.changeResult = const PasswordChanged(),
  });

  final PasswordResetResult result;

  /// Ce que rend l'Edge Function, du point de vue de l'ecran.
  final PasswordChangeResult changeResult;

  final List<String> requested = <String>[];
  final List<String> passwords = <String>[];

  /// Jetons envoyes au serveur, avec leur mot de passe.
  final List<(String, String)> jetonsEnvoyes = <(String, String)>[];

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
  Future<void> updatePassword(
    String password, {
    String? currentPassword,
  }) async => passwords.add(password);

  @override
  Future<PasswordChangeResult> changePasswordWithToken({
    required String tokenHash,
    required String password,
  }) async {
    jetonsEnvoyes.add((tokenHash, password));
    return changeResult;
  }

  /// AUTH-1 : compte par defaut, la portee locale. Les doubles n'ont rien
  /// a simuler de plus tant qu'ils ne testent pas la reprise de controle.
  @override
  Future<EmailChangeRequestResult> requestEmailChange({
    required String email,
    required String currentPassword,
  }) async => EmailChangeRequested(email);

  @override
  Future<EmailChangeConfirmResult> confirmEmailChange(String tokenHash) async =>
      const EmailChangeConfirmed(null);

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
          locale: const Locale('fr'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(body: PasswordResetSheet(email: email)),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  group('Demande de réinitialisation', () {
    testWidgets('l’adresse déjà saisie est reprise', (tester) async {
      // Quelqu'un qui vient d'echouer a se connecter n'a pas a la retaper.
      final auth = RecordingAuthRepository();
      await pumpSheet(tester, auth, email: 'agent@demo.invalid');

      expect(find.text('agent@demo.invalid'), findsOneWidget);
    });

    testWidgets('une adresse vide est refusée avant tout appel', (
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
      expect(find.text('Vérifiez vos courriels'), findsOneWidget);
    });

    testWidgets('un quota atteint se dit, lui', (tester) async {
      // L'utilisateur doit savoir qu'il attendra, sinon il redemande dix
      // fois et aggrave la situation.
      final auth = RecordingAuthRepository(
        result: const PasswordResetUnavailable(
          'Trop de demandes en peu de temps. Réessayez dans une heure.',
        ),
      );
      await pumpSheet(tester, auth, email: 'agent@demo.invalid');

      await tester.tap(find.text('Envoyer le lien'));
      await tester.pumpAndSettle();

      expect(find.textContaining('Trop de demandes'), findsOneWidget);
      expect(
        find.text('Vérifiez vos courriels'),
        findsNothing,
        reason: 'rien n’est parti : ne pas laisser croire le contraire',
      );
    });
  });

  group('La réponse ne dit jamais si le compte existe', () {
    testWidgets('le message reste conditionnel', (tester) async {
      final auth = RecordingAuthRepository();
      await pumpSheet(tester, auth, email: 'inconnu@demo.invalid');

      await tester.tap(find.text('Envoyer le lien'));
      await tester.pumpAndSettle();

      // « SI un compte existe », jamais « un courriel a ete envoye ».
      expect(find.textContaining('Si un compte existe'), findsOneWidget);
    });

    testWidgets('aucune formulation n’affirme l’envoi', (tester) async {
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
              '« $forbidden » transformerait cet écran en annuaire de '
              'comptes',
        );
      }
    });
  });

  /// L ecran de choix, tel qu il s ouvre depuis un lien.
  Future<void> pumpScreen(
    WidgetTester tester,
    RecordingAuthRepository auth, {
    String? tokenHash,
  }) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authRepositoryProvider.overrideWithValue(auth),
          // AUCUNE SESSION. C est le point : l ecran doit fonctionner sans.
          authUserProvider.overrideWith((ref) => Stream<AuthUser?>.value(null)),
        ],
        child: MaterialApp(
          locale: const Locale('fr'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: NewPasswordScreen(tokenHash: tokenHash),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> saisirEtValider(WidgetTester tester, String motDePasse) async {
    final champs = find.byType(TextFormField);
    await tester.enterText(champs.at(0), motDePasse);
    await tester.enterText(champs.at(1), motDePasse);
    await tester.tap(find.text('Enregistrer'));
    await tester.pumpAndSettle();
  }

  group('Choix du mot de passe par jeton, sans session', () {
    testWidgets('le formulaire s’ouvre sans aucune session', (tester) async {
      final auth = RecordingAuthRepository();
      await pumpScreen(tester, auth, tokenHash: 'jeton-abc');

      expect(find.byType(TextFormField), findsNWidgets(2));
      expect(find.textContaining('a expiré'), findsNothing);
    });

    testWidgets('le jeton part au serveur, la session n’est pas touchée', (
      tester,
    ) async {
      final auth = RecordingAuthRepository();
      await pumpScreen(tester, auth, tokenHash: 'jeton-abc');

      await saisirEtValider(tester, 'nouveaumotdepasse');

      expect(auth.jetonsEnvoyes, <(String, String)>[
        ('jeton-abc', 'nouveaumotdepasse'),
      ]);
      expect(
        auth.passwords,
        isEmpty,
        reason:
            'updatePassword suppose une session : le chemin par jeton '
            'ne doit jamais y passer',
      );
    });

    testWidgets('le succès’annonce que tout est déconnecté', (tester) async {
      final auth = RecordingAuthRepository();
      await pumpScreen(tester, auth, tokenHash: 'jeton-abc');

      await saisirEtValider(tester, 'nouveaumotdepasse');

      expect(find.text('Mot de passe changé'), findsOneWidget);
      expect(
        find.textContaining('sessions du compte ont été fermées'),
        findsOneWidget,
      );
      expect(find.text('Se connecter'), findsOneWidget);
    });

    testWidgets('un jeton refusé renvoie demander un courriel', (tester) async {
      final auth = RecordingAuthRepository(
        changeResult: const PasswordChangeTokenRefused(),
      );
      await pumpScreen(tester, auth, tokenHash: 'jeton-mort');

      await saisirEtValider(tester, 'nouveaumotdepasse');

      expect(find.textContaining('a expiré ou a déjà servi'), findsOneWidget);
      expect(find.text('Mot de passe changé'), findsNothing);
    });

    testWidgets('sans jeton ni session, rien n’est propose', (tester) async {
      final auth = RecordingAuthRepository();
      await pumpScreen(tester, auth);

      expect(find.byType(TextFormField), findsNothing);
      expect(find.textContaining('a expiré'), findsOneWidget);
    });
  });
}
