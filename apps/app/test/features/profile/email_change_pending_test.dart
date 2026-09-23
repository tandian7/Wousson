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

/// Un changement d'adresse a moitie confirme se dit.
///
/// CE TEST EXISTE PARCE QUE LE DEFAUT EST ARRIVE EN PRODUCTION. Un
/// changement demande et pas encore confirme n'apparaissait nulle part :
/// le formulaire redevenait vide, comme avant la demande. L'utilisateur se
/// connectait avec la nouvelle adresse, se voyait refuse, et cherchait la
/// panne du cote de son mot de passe.
///
/// L'encart repond aux deux seules questions qu'il se pose : ou est le
/// lien, et avec quelle adresse se connecter en attendant.
void main() {
  Future<void> monter(WidgetTester tester, {String? enAttente}) async {
    tester.view
      ..physicalSize = const Size(430, 1200)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authRepositoryProvider.overrideWithValue(
            _AuthFige(
              AuthUser(
                id: 'u1',
                email: 'ousmane@demo.invalid',
                pendingEmail: enAttente,
              ),
            ),
          ),
          profileRepositoryProvider.overrideWithValue(_ProfilMuet()),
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

  testWidgets('un changement en attente nomme les deux adresses', (
    tester,
  ) async {
    await monter(tester, enAttente: 'lansana@demo.invalid');

    expect(find.text('Changement d’adresse en attente'), findsOneWidget);

    // LES DEUX ADRESSES SONT NOMMEES. « Ouvrez le lien » ne suffit pas :
    // celui qui est bloque doit savoir dans QUELLE boite le chercher, et
    // avec quelle adresse se connecter en attendant.
    expect(
      find.textContaining('lansana@demo.invalid'),
      findsAtLeastNWidgets(1),
    );
    expect(
      find.textContaining('ousmane@demo.invalid'),
      findsAtLeastNWidgets(1),
    );
  });

  testWidgets('sans changement en attente, aucun encart', (tester) async {
    await monter(tester);

    expect(find.text('Changement d’adresse en attente'), findsNothing);
  });
}

/// Identite figee : ce test ne regarde que ce que l'ecran en fait.
class _AuthFige implements AuthRepository {
  _AuthFige(this._user);

  final AuthUser _user;

  @override
  AuthUser? get currentUser => _user;

  @override
  Stream<AuthUser?> get userChanges => Stream<AuthUser?>.value(_user);

  @override
  dynamic noSuchMethod(Invocation invocation) => Future<dynamic>.value();
}

class _ProfilMuet implements ProfileRepository {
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
