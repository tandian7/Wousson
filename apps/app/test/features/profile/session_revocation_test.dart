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

/// Reprendre le controle d'un compte compromis.
///
/// CONSTAT D'AUDIT AUTH-1. `signOut()` de GoTrue est en portee `local` :
/// se deconnecter ne ferme que l'appareil courant. Sans ecran « appareils
/// connectes », quelqu'un dont le mot de passe a fuite n'avait aucun moyen
/// d'expulser l'intrus.
///
/// CE FICHIER FIGE LE COMPORTEMENT REEL plutot que de le supposer : GoTrue
/// v2.196 ne ferme pas les autres sessions lors d'un changement de mot de
/// passe, et l'application ne s'en remet pas a lui -- elle le demande.
class _AuthEspion implements AuthRepository {
  int motsDePasseChanges = 0;
  int autresSessionsFermees = 0;
  int deconnexionsLocales = 0;

  /// Ordre des appels : le mot de passe doit changer AVANT la revocation.
  final List<String> ordre = <String>[];

  @override
  AuthUser? get currentUser =>
      const AuthUser(id: 'u1', email: 'moi@demo.invalid');

  @override
  Stream<AuthUser?> get userChanges => Stream<AuthUser?>.value(currentUser);

  @override
  Future<SignInResult> signInWithPassword({
    required String email,
    required String password,
  }) async => const SignInRejected();

  @override
  Future<PasswordResetResult> requestPasswordReset(String email) async =>
      const PasswordResetRequested();

  @override
  Future<void> updatePassword(String password) async {
    motsDePasseChanges += 1;
    ordre.add('mot de passe');
  }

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
  Future<void> updateIdentity({String? fullName, String? phone}) async {}

  @override
  Future<void> updateEmail(String email) async {}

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

  testWidgets('changer son mot de passe deconnecte les autres appareils', (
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
      reason: 'le changement de mot de passe doit revoquer les autres sessions',
    );

    // L'ORDRE COMPTE. Revoquer avant de changer laisserait une fenetre ou
    // l'intrus peut se reconnecter avec l'ancien mot de passe.
    expect(auth.ordre, <String>['mot de passe', 'autres sessions']);

    // ET L'UTILISATEUR RESTE CONNECTE ICI. `others` et non `global` : le
    // deconnecter lui aussi transformerait une mesure de securite en
    // punition, et il hesiterait a s'en servir.
    expect(auth.deconnexionsLocales, 0);
  });

  testWidgets('les autres appareils se ferment sans changer de mot de passe', (
    tester,
  ) async {
    await monter(tester);

    // POUR CELUI QUI DOUTE SANS VOULOIR TOUT CHANGER : un telephone oublie
    // chez un client, une session laissee ouverte sur un poste partage.
    await saisir(tester, 'Mot de passe actuel', 'ancien-mot-de-passe');

    await tester.tap(
      find.widgetWithText(OutlinedButton, 'Deconnecter les autres appareils'),
    );
    await tester.pumpAndSettle();

    expect(auth.autresSessionsFermees, 1);
    expect(auth.motsDePasseChanges, 0);
    expect(auth.deconnexionsLocales, 0);
  });

  testWidgets('sans le mot de passe actuel, rien ne part', (tester) async {
    await monter(tester);

    // UN POSTE LAISSE DEVERROUILLE CINQ MINUTES ne doit pas suffire a
    // deconnecter quelqu'un de partout.
    final bouton = tester.widget<OutlinedButton>(
      find.widgetWithText(OutlinedButton, 'Deconnecter les autres appareils'),
    );

    expect(bouton.onPressed, isNull);
    expect(auth.autresSessionsFermees, 0);
  });
}
