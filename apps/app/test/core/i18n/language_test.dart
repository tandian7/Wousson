import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:wousson/app/providers.dart';
import 'package:wousson/app/theme/wousson_theme.dart';
import 'package:wousson/core/auth/auth_repository.dart';
import 'package:wousson/core/i18n/app_language.dart';
import 'package:wousson/core/i18n/l10n.dart';
import 'package:wousson/core/i18n/language_controller.dart';
import 'package:wousson/core/i18n/language_store.dart';
import 'package:wousson/features/auth/presentation/sign_in_screen.dart';
import 'package:wousson/features/profile/data/profile_repository.dart';
import 'package:wousson/features/profile/domain/user_profile.dart';
import 'package:wousson/features/profile/presentation/settings/language_panel.dart';
import 'package:wousson/shared/widgets/wousson_language_menu.dart';

/// La langue suit le compte, l'appareil s'en souvient (ADR-022).
void main() {
  tearDown(() => Intl.defaultLocale = null);

  ProviderContainer conteneur({
    LanguageStore? store,
    AuthUser? user,
    _Profils? profils,
  }) {
    final container = ProviderContainer(
      overrides: [
        languageStoreProvider.overrideWithValue(store ?? MemoryLanguageStore()),
        authUserProvider.overrideWith((ref) => Stream.value(user)),
        profileRepositoryProvider.overrideWithValue(profils ?? _Profils()),
      ],
    );
    addTearDown(container.dispose);
    // Riverpod met en pause un provider que personne n'ecoute : sans ces
    // ecoutes, `.future` n'aboutirait jamais.
    container
      ..listen(authUserProvider, (_, _) {})
      ..listen(languageProvider, (_, _) {});
    return container;
  }

  test('sans compte ni souvenir, l’application parle français', () {
    expect(conteneur().read(languageProvider), AppLanguage.fr);
  });

  test('après une déconnexion, l’appareil se souvient de l’anglais', () {
    final container = conteneur(store: MemoryLanguageStore(AppLanguage.en));
    expect(container.read(languageProvider), AppLanguage.en);
    expect(Intl.defaultLocale, 'en');
  });

  test('sans compte, le choix reste sur l’appareil', () async {
    final store = MemoryLanguageStore();
    final profils = _Profils();
    final container = conteneur(store: store, profils: profils);

    await container.read(languageProvider.notifier).choose(AppLanguage.en);

    expect(container.read(languageProvider), AppLanguage.en);
    expect(store.read(), AppLanguage.en);
    expect(profils.ecrit, isEmpty, reason: 'aucun compte à mettre à jour');
  });

  test('connecté, le choix s’écrit aussi sur le compte', () async {
    final profils = _Profils();
    final container = conteneur(
      user: const AuthUser(id: 'u1'),
      profils: profils,
    );
    await container.read(authUserProvider.future);

    await container.read(languageProvider.notifier).choose(AppLanguage.en);
    await container.read(userProfileProvider.future);

    expect(profils.ecrit, <String>['en']);
    expect(container.read(languageProvider), AppLanguage.en);
  });

  test('la langue du compte l’emporte sur celle de l’appareil', () async {
    final store = MemoryLanguageStore(AppLanguage.fr);
    final container = conteneur(
      store: store,
      user: const AuthUser(id: 'u1'),
      profils: _Profils(locale: 'en'),
    );
    container.read(languageProvider);

    await container.read(authUserProvider.future);
    await container.read(userProfileProvider.future);

    expect(container.read(languageProvider), AppLanguage.en);
    expect(store.read(), AppLanguage.en, reason: 'l’appareil s’aligne');
  });

  test(
    'si le compte refuse, la langue reste changée et l’erreur remonte',
    () async {
      final container = conteneur(
        user: const AuthUser(id: 'u1'),
        profils: _Profils(echoue: true),
      );
      await container.read(authUserProvider.future);

      await expectLater(
        container.read(languageProvider.notifier).choose(AppLanguage.en),
        throwsA(isA<StateError>()),
      );
      expect(container.read(languageProvider), AppLanguage.en);
    },
  );

  test(
    'une relecture du compte ne défait pas un choix qu’il a refusé',
    () async {
      final container = conteneur(
        user: const AuthUser(id: 'u1'),
        profils: _Profils(echoue: true),
      );
      await container.read(authUserProvider.future);
      await container.read(userProfileProvider.future);

      await expectLater(
        container.read(languageProvider.notifier).choose(AppLanguage.en),
        throwsA(isA<StateError>()),
      );
      container.invalidate(userProfileProvider);
      await container.read(userProfileProvider.future);

      expect(container.read(languageProvider), AppLanguage.en);
    },
  );

  test('une langue changée ailleurs sur le compte s’applique', () async {
    final profils = _Profils();
    final container = conteneur(
      user: const AuthUser(id: 'u1'),
      profils: profils,
    );
    await container.read(authUserProvider.future);
    await container.read(userProfileProvider.future);
    expect(container.read(languageProvider), AppLanguage.fr);

    profils.locale = 'en';
    container.invalidate(userProfileProvider);
    await container.read(userProfileProvider.future);

    expect(container.read(languageProvider), AppLanguage.en);
  });

  test('un code inconnu retombe sur le français', () {
    expect(AppLanguage.fromCode('de'), AppLanguage.fr);
    expect(AppLanguage.fromCode(null), AppLanguage.fr);
  });

  testWidgets('choisir English change l’écran tout de suite', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          languageStoreProvider.overrideWithValue(MemoryLanguageStore()),
          authUserProvider.overrideWith((ref) => Stream.value(null)),
        ],
        child: Consumer(
          builder: (context, ref, _) => MaterialApp(
            theme: WoussonTheme.light,
            locale: ref.watch(languageProvider).locale,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const Scaffold(body: LanguagePanel()),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Langue de l’application'), findsOneWidget);
    expect(find.text('Français'), findsOneWidget);
    expect(find.text('English'), findsOneWidget);

    await tester.tap(find.text('English'));
    await tester.pumpAndSettle();

    expect(find.text('App language'), findsOneWidget);
    expect(find.text('Langue de l’application'), findsNothing);
  });

  testWidgets('avant la connexion, le coin de l’écran change la langue', (
    tester,
  ) async {
    final store = MemoryLanguageStore();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          languageStoreProvider.overrideWithValue(store),
          authUserProvider.overrideWith((ref) => Stream.value(null)),
        ],
        child: Consumer(
          builder: (context, ref, _) => MaterialApp(
            theme: WoussonTheme.light,
            locale: ref.watch(languageProvider).locale,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const SignInScreen(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Se connecter'), findsOneWidget);

    await tester.tap(find.byType(WoussonLanguageMenu));
    await tester.pumpAndSettle();
    await tester.tap(find.text('English').last);
    await tester.pumpAndSettle();

    expect(find.text('Sign in'), findsOneWidget);
    expect(find.text('Se connecter'), findsNothing);
    expect(
      store.read(),
      AppLanguage.en,
      reason: 'gardé pour la prochaine fois',
    );
  });
}

class _Profils implements ProfileRepository {
  _Profils({this.locale = 'fr', this.echoue = false});

  String locale;
  final bool echoue;
  final List<String> ecrit = <String>[];

  @override
  Future<UserProfile?> current() async => UserProfile(id: 'u1', locale: locale);

  @override
  Future<void> setSelfOperates({required bool enabled}) async {}

  @override
  Future<void> updateLocale(String code) async {
    if (echoue) throw StateError('réseau coupé');
    ecrit.add(code);
    locale = code;
  }

  @override
  Future<bool> verifyPassword(String password) async => true;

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
