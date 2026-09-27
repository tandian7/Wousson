import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wousson/app/providers.dart';
import 'package:wousson/app/theme/wousson_theme.dart';
import 'package:wousson/features/onboarding/data/signup_repository.dart';
import 'package:wousson/features/onboarding/presentation/sign_up_screen.dart';
import 'package:wousson/l10n/generated/app_localizations.dart';
import 'package:wousson/shared/widgets/wousson_site_link.dart';

/// L'inscription : une adresse, un mot de passe, une case (ADR-023).
void main() {
  late _Signups signups;

  Future<void> pump(WidgetTester tester) async {
    signups = _Signups();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [signupRepositoryProvider.overrideWithValue(signups)],
        child: MaterialApp(
          theme: WoussonTheme.light,
          locale: const Locale('fr'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const SignUpScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  FilledButton button(WidgetTester tester) =>
      tester.widget<FilledButton>(find.byType(FilledButton));

  testWidgets('aucun lien juridique sur la page, une seule case', (
    tester,
  ) async {
    await pump(tester);
    expect(find.byType(WoussonSiteLinkGroup), findsNothing);
    expect(find.byType(Checkbox), findsOneWidget);
    expect(
      find.text(
        'J’accepte les conditions générales et la politique de '
        'confidentialité.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('le bouton reste désactivé tant que la case n’est pas cochée', (
    tester,
  ) async {
    await pump(tester);
    await tester.enterText(find.byType(TextFormField).at(0), 'a@b.gn');
    await tester.enterText(find.byType(TextFormField).at(1), 'motdepasse');
    await tester.pump();
    expect(button(tester).onPressed, isNull);

    await tester.tap(find.byType(Checkbox));
    await tester.pump();
    expect(button(tester).onPressed, isNotNull);

    await tester.tap(find.byType(FilledButton));
    await tester.pumpAndSettle();
    expect(signups.requested, <String>['a@b.gn']);
  });

  testWidgets('décocher la case désactive de nouveau le bouton', (
    tester,
  ) async {
    await pump(tester);
    await tester.tap(find.byType(Checkbox));
    await tester.pump();
    await tester.tap(find.byType(Checkbox));
    await tester.pump();
    expect(button(tester).onPressed, isNull);
  });
}

class _Signups implements SignupRepository {
  final List<String> requested = <String>[];

  @override
  Future<SignupResult> requestSignup({
    required String email,
    required String password,
  }) async {
    requested.add(email);
    return const SignupRequested();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
