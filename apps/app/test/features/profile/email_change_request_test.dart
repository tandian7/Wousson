import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wousson/app/providers.dart';
import 'package:wousson/app/theme/wousson_theme.dart';
import 'package:wousson/core/auth/auth_repository.dart';
import 'package:wousson/features/profile/data/profile_repository.dart';
import 'package:wousson/features/profile/domain/user_profile.dart';
import 'package:wousson/features/profile/presentation/settings/security_panel.dart';
import 'package:wousson/l10n/generated/app_localizations.dart';

/// Ce que l'ecran envoie quand on demande une nouvelle adresse.
///
/// LE MOT DE PASSE REPART AVEC LA DEMANDE, et c'est le changement de
/// l'ADR-017. L'ecran le verifiait lui-meme par `signInWithPassword`, ce qui
/// OUVRAIT une session et remplacait les jetons de l'appareil a chaque
/// tentative, reussie ou non. C'est le serveur qui verifie desormais, dans
/// le meme appel.
void main() {
  Future<(_AuthEspion, _ProfilEspion)> monter(
    WidgetTester tester, {
    EmailChangeRequestResult reponse = const EmailChangeRequested(
      'nouvelle@demo.invalid',
    ),
  }) async {
    tester.view
      ..physicalSize = const Size(430, 1400)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final auth = _AuthEspion(reponse);
    final profil = _ProfilEspion();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authRepositoryProvider.overrideWithValue(auth),
          authUserProvider.overrideWith(
            (ref) => Stream<AuthUser?>.value(
              const AuthUser(id: 'u1', email: 'ancienne@demo.invalid'),
            ),
          ),
          profileRepositoryProvider.overrideWithValue(profil),
        ],
        child: MaterialApp(
          locale: const Locale('fr'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: WoussonTheme.light,
          home: const Scaffold(
            body: SingleChildScrollView(child: SecurityPanel()),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return (auth, profil);
  }

  Future<void> remplirEtEnvoyer(WidgetTester tester) async {
    await tester.enterText(
      find.widgetWithText(TextField, 'Mot de passe actuel'),
      'motdepasseactuel',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Nouvelle adresse'),
      '  Nouvelle@Demo.Invalid  ',
    );
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(OutlinedButton, 'Changer l’adresse'));
    await tester.pumpAndSettle();
  }

  testWidgets('la demande porte l’adresse et le mot de passe actuel', (
    tester,
  ) async {
    final (auth, _) = await monter(tester);
    await remplirEtEnvoyer(tester);

    expect(auth.demandes, hasLength(1));
    expect(auth.demandes.single, ('Nouvelle@Demo.Invalid', 'motdepasseactuel'));
  });

  testWidgets('aucune session n’est ouverte pour vérifier le mot de passe', (
    tester,
  ) async {
    final (auth, profil) = await monter(tester);
    await remplirEtEnvoyer(tester);

    // `verifyPassword` se connecte reellement : l'appeler ici remplacerait
    // les jetons de l'appareil a chaque tentative, y compris ratee.
    expect(profil.verifications, 0);
    expect(auth.connexions, 0);
  });

  testWidgets('la réponse nomme la boîte ou chercher le lien', (tester) async {
    await monter(tester);
    await remplirEtEnvoyer(tester);

    expect(
      find.textContaining('nouvelle@demo.invalid'),
      findsAtLeastNWidgets(1),
    );
    expect(find.textContaining('adresse actuelle'), findsAtLeastNWidgets(1));
  });

  testWidgets('un mot de passe refusé ne parle pas d’adresse', (tester) async {
    await monter(tester, reponse: const EmailChangePasswordRefused());
    await remplirEtEnvoyer(tester);

    expect(
      find.text('Le mot de passe actuel ne correspond pas.'),
      findsOneWidget,
    );
  });

  testWidgets('une adresse déjà prise se dit telle quelle', (tester) async {
    await monter(
      tester,
      reponse: const EmailChangeAddressRefused(
        'Cette adresse est déjà utilisée par un autre compte.',
      ),
    );
    await remplirEtEnvoyer(tester);

    // PAS « MOT DE PASSE INCORRECT ». Confondre les deux enverrait
    // quelqu'un retaper un mot de passe juste jusqu'a douter de lui.
    expect(
      find.textContaining('déjà utilisée par un autre compte'),
      findsOneWidget,
    );
  });
}

/// Depot d'authentification qui note ce qu'on lui demande.
class _AuthEspion implements AuthRepository {
  _AuthEspion(this._reponse);

  final EmailChangeRequestResult _reponse;

  /// Les couples (adresse, mot de passe) recus.
  final List<(String, String)> demandes = <(String, String)>[];

  /// Toute connexion reelle : il ne doit y en avoir aucune.
  int connexions = 0;

  @override
  Future<EmailChangeRequestResult> requestEmailChange({
    required String email,
    required String currentPassword,
  }) async {
    demandes.add((email, currentPassword));
    return _reponse;
  }

  @override
  Future<SignInResult> signInWithPassword({
    required String email,
    required String password,
  }) async {
    connexions += 1;
    return const SignInRejected();
  }

  @override
  Stream<AuthUser?> get userChanges => const Stream<AuthUser?>.empty();

  @override
  dynamic noSuchMethod(Invocation invocation) => Future<dynamic>.value();
}

class _ProfilEspion implements ProfileRepository {
  int verifications = 0;

  @override
  Future<bool> verifyPassword(String password) async {
    verifications += 1;
    return true;
  }

  @override
  Future<UserProfile?> current() async => null;

  @override
  Future<void> updateLocale(String code) async {}

  @override
  Future<void> setSelfOperates({required bool enabled}) async {}

  @override
  Future<void> updateIdentity({String? fullName, String? phone}) async {}

  @override
  Future<String> uploadAvatar({
    required Uint8List bytes,
    required String extension,
  }) async => '';

  @override
  Future<void> removeAvatar() async {}

  @override
  Future<String?> avatarUrl(String? path) async => null;
}
