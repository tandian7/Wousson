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

/// Reprendre le controle d'un compte compromis.
///
/// CONSTAT D'AUDIT AUTH-1. `signOut()` de GoTrue est en portee `local` :
/// se deconnecter ne ferme que l'appareil courant, et quelqu'un dont le
/// mot de passe a fuite n'avait aucun moyen d'expulser l'intrus.
///
/// LE CHANGEMENT DE MOT DE PASSE EST LE SEUL CHEMIN, et il ferme les
/// autres sessions sans qu'on ait a le demander. C'est donc la seule
/// propriete a tenir, et ce fichier la tient.
///
/// CE FICHIER FIGE LE COMPORTEMENT REEL plutot que de le supposer : GoTrue
/// v2.196 ne ferme pas les autres sessions lors d'un changement de mot de
/// passe, et l'application ne s'en remet pas a lui, elle le demande.
class _AuthEspion implements AuthRepository {
  int motsDePasseChanges = 0;
  int autresSessionsFermees = 0;
  int deconnexionsLocales = 0;

  /// Ce que l'ecran a transmis comme ancien mot de passe.
  String? ancienTransmis;

  /// Ordre des appels : le mot de passe doit changer AVANT la revocation.
  final List<String> ordre = <String>[];

  @override
  AuthUser? get currentUser =>
      const AuthUser(id: 'u1', email: 'moi@demo.invalid');

  @override
  Stream<AuthUser?> get userChanges => Stream<AuthUser?>.value(currentUser);

  @override
  Stream<void> get passwordRecoveries => const Stream<void>.empty();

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
  }) async {
    motsDePasseChanges += 1;
    ancienTransmis = currentPassword;
    ordre.add('mot de passe');
  }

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

  @override
  Future<void> signOutOtherSessions() async {
    autresSessionsFermees += 1;
    ordre.add('autres sessions');
  }

  @override
  Future<void> signOut() async {
    deconnexionsLocales += 1;
  }
}

/// Le mot de passe actuel est verifie avant toute operation sensible.
class _ProfilAcceptant implements ProfileRepository {
  @override
  Future<bool> verifyPassword(String password) async => true;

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

void main() {
  late _AuthEspion auth;

  Future<void> monter(WidgetTester tester) async {
    auth = _AuthEspion();
    tester.view
      ..physicalSize = const Size(430, 900)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authRepositoryProvider.overrideWithValue(auth),
          profileRepositoryProvider.overrideWithValue(_ProfilAcceptant()),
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
  }

  Future<void> saisir(WidgetTester tester, String champ, String valeur) async {
    await tester.enterText(find.widgetWithText(TextField, champ), valeur);
    await tester.pumpAndSettle();
  }

  testWidgets('changer son mot de passe déconnecté les autres appareils', (
    tester,
  ) async {
    await monter(tester);

    await saisir(tester, 'Mot de passe actuel', 'ancien-mot-de-passe');
    await saisir(tester, 'Nouveau mot de passe', 'nouveau-mot-de-passe');
    await saisir(
      tester,
      'Confirmer le nouveau mot de passe',
      'nouveau-mot-de-passe',
    );

    await tester.tap(
      find.widgetWithText(FilledButton, 'Changer le mot de passe'),
    );
    await tester.pumpAndSettle();

    expect(auth.motsDePasseChanges, 1);

    // LA PROPRIETE QUI FERME AUTH-1. GoTrue ne le fait pas de lui-meme :
    // sans cet appel, quelqu'un qui change son mot de passe parce qu'il le
    // croit compromis laisserait l'intrus connecte.
    expect(
      auth.autresSessionsFermees,
      1,
      reason: 'le changement de mot de passe doit révoquer les autres sessions',
    );

    // L'ORDRE COMPTE. Revoquer avant de changer laisserait une fenetre ou
    // l'intrus peut se reconnecter avec l'ancien mot de passe.
    expect(auth.ordre, <String>['mot de passe', 'autres sessions']);

    // ET L'UTILISATEUR RESTE CONNECTE ICI. `others` et non `global` : le
    // deconnecter lui aussi transformerait une mesure de securite en
    // punition, et il hesiterait a s'en servir.
    expect(auth.deconnexionsLocales, 0);
  });

  testWidgets('l’ancien mot de passe part avec le nouveau', (tester) async {
    await monter(tester);

    // CE QUI CASSAIT LE CHANGEMENT DEPUIS LES PARAMETRES. L'ecran verifiait
    // l'ancien mot de passe puis ne l'envoyait pas : GoTrue, qui le reclame
    // dans l'appel lui-meme, refusait l'ecriture en repondant « Current
    // password required when setting new password ». La verification cote
    // client ne remplace pas la transmission.
    await saisir(tester, 'Mot de passe actuel', 'ancien-mot-de-passe');
    await saisir(tester, 'Nouveau mot de passe', 'nouveau-mot-de-passe');
    await saisir(
      tester,
      'Confirmer le nouveau mot de passe',
      'nouveau-mot-de-passe',
    );

    await tester.tap(
      find.widgetWithText(FilledButton, 'Changer le mot de passe'),
    );
    await tester.pumpAndSettle();

    expect(auth.ancienTransmis, 'ancien-mot-de-passe');
  });

  testWidgets('sans le mot de passe actuel, rien ne part', (tester) async {
    await monter(tester);

    // UN POSTE LAISSE DEVERROUILLE CINQ MINUTES ne doit rien permettre.
    // Les deux gestes de cet ecran exigent le mot de passe actuel : celui
    // qui change l'adresse de connexion comme celui qui change le mot de
    // passe. Sans lui, les deux boutons restent morts.
    await saisir(tester, 'Nouvelle adresse', 'moi@ailleurs.invalid');
    await saisir(tester, 'Nouveau mot de passe', 'nouveau-mot-de-passe');
    await saisir(
      tester,
      'Confirmer le nouveau mot de passe',
      'nouveau-mot-de-passe',
    );

    expect(
      tester
          .widget<OutlinedButton>(
            find.widgetWithText(OutlinedButton, 'Changer l’adresse'),
          )
          .onPressed,
      isNull,
    );
    expect(
      tester
          .widget<FilledButton>(
            find.widgetWithText(FilledButton, 'Changer le mot de passe'),
          )
          .onPressed,
      isNull,
    );

    expect(auth.motsDePasseChanges, 0);
    expect(auth.autresSessionsFermees, 0);
  });
}
