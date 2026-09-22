import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wousson/app/providers.dart';
import 'package:wousson/app/shell/web_sidebar.dart';
import 'package:wousson/app/theme/wousson_theme.dart';
import 'package:wousson/core/identity/user_context.dart';
import 'package:wousson/core/permissions/roles.dart';
import 'package:wousson/features/farms/domain/farm.dart';
import 'package:wousson/features/farms/presentation/farm_selector.dart';
import 'package:wousson/l10n/generated/app_localizations.dart';
import 'package:wousson/shared/widgets/brand/wousson_logo.dart';

/// L'en-tete de la sidebar, replie et deploye.
///
/// DEUX DEFAUTS QUI NE SE VOIENT PAS DANS UN DIFF :
///
///   * replie, la marque et le bouton se partageaient 44 px dont le bouton
///     prenait quarante. Il restait quatre pixels au logo, qui s'ecrasait
///     jusqu'a disparaitre ;
///   * une ferme unique laissait deux filets colles sous l'en-tete : le
///     selecteur disparaissait, son encadrement restait.
void main() {
  Farm farm(String id, String name) => Farm(id: id, name: name, isActive: true);

  Future<void> pump(
    WidgetTester tester, {
    required bool collapsed,
    required List<Farm> farms,
  }) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          accessibleFarmsProvider.overrideWith((ref) async => farms),
          userContextProvider.overrideWith(
            (ref) async => const UserContext(
              userId: 'u',
              isPlatformAdmin: false,
              organizationId: 'org',
              role: OrgRole.farmManager,
              status: MemberStatus.active,
              farmIds: <String>{'farm-1', 'farm-2'},
            ),
          ),
        ],
        child: MaterialApp(
          locale: const Locale('fr'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: WoussonTheme.light,
          home: Scaffold(
            body: WebSidebar(
              currentPath: '/livestock',
              collapsed: collapsed,
              onToggle: () {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('replié, la marque garde une largeur utile', (tester) async {
    await pump(
      tester,
      collapsed: true,
      farms: <Farm>[farm('farm-1', 'Kindia')],
    );

    final logo = find.byType(WoussonLogo);
    expect(logo, findsOneWidget);

    // Quatre pixels, c'etait le symptome : l'Expanded ne recevait que ce
    // que le bouton lui laissait. A sa taille naturelle, une marque de
    // 28 px de haut en fait une vingtaine de large.
    expect(
      tester.getSize(logo).width,
      greaterThan(16),
      reason: 'la marque s’ecrasait entre la marge et le bouton',
    );

    expect(tester.takeException(), isNull);
  });

  testWidgets('la barre ne porte aucun sélecteur de ferme', (tester) async {
    // IL EST DANS LA BARRE HAUTE, POUR TOUTES LES LARGEURS. La sidebar en
    // portait un second : sur grand ecran, la meme liste apparaissait deux
    // fois a trente centimetres d'ecart.
    await pump(
      tester,
      collapsed: false,
      farms: <Farm>[farm('farm-1', 'Kindia'), farm('farm-2', 'Coyah')],
    );

    expect(find.byType(FarmSelector), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
