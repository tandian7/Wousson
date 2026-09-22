import 'package:flutter_test/flutter_test.dart';
import 'package:wousson/app/shell/nav_label.dart';
import 'package:wousson/app/shell/profile_menu.dart';
import 'package:wousson/app/shell/shell_routes.dart';
import 'package:wousson/core/links/public_site.dart';
import 'package:wousson/features/profile/domain/settings_tab.dart';

/// Le menu du profil, sur grand ecran.
///
/// SA COMPOSITION EST UNE DEMANDE, pas un choix d'implementation : trois
/// blocs, dans cet ordre, avec ces entrees. Ce fichier la fige pour qu'un
/// ajout distrait ne la defasse pas.
void main() {
  test('trois blocs, dans l’ordre demande', () {
    expect(profileMenuBlocks, hasLength(3));
    expect(profileMenuBlocks[0], hasLength(3));
    expect(profileMenuBlocks[1], hasLength(4));
    expect(profileMenuBlocks[2], hasLength(1));
  });

  test('le compte d’abord', () {
    expect(profileMenuBlocks[0].map((e) => e.label), <NavLabel>[
      NavLabel.myProfile,
      NavLabel.settings,
      NavLabel.language,
    ]);
  });

  // DEUX ECRANS, PAS QUATRE. Le profil a son ecran, les reglages le leur.
  // Lister ici la securite et les notifications les montrait deux fois, et
  // laissait deviner lequel des deux faisait foi.
  //
  // LA LANGUE EST L'EXCEPTION, et une seule. Celui qui a bascule par erreur
  // dans une langue qu'il ne lit pas doit la retrouver a son icone, sans
  // avoir a deviner quel intitule mene aux parametres. Elle ouvre la
  // rubrique Langue de ce meme ecran, pas un troisieme.
  test('le compte mène à deux écrans distincts', () {
    final routes = profileMenuBlocks[0]
        .map((e) => e.action)
        .whereType<OpenRoute>()
        .map((a) => a.route)
        .toSet();

    expect(routes, <String>{'/account', '/parametres'});
  });

  // LE PROFIL N'EST PLUS UNE RUBRIQUE DES PARAMETRES : aucune entree ne
  // doit y renvoyer par un `?tab=` reste en place.
  test('aucune entrée ne visé une rubrique inconnue', () {
    for (final entry in profileMenuBlocks.expand((block) => block)) {
      if (entry.action case OpenRoute(:final path)) {
        final tab = Uri.parse(path).queryParameters['tab'];
        if (tab == null) continue;
        expect(
          SettingsTab.values.map((t) => t.slug),
          contains(tab),
          reason: '${entry.label} visé la rubrique inconnue "$tab"',
        );
      }
    }
  });

  test('puis l’aide et le droit', () {
    expect(profileMenuBlocks[1].map((e) => e.label), <NavLabel>[
      NavLabel.helpAndSupport,
      NavLabel.privacyPolicy,
      NavLabel.legalNotice,
      NavLabel.termsOfUse,
    ]);
  });

  test('la déconnexion ferme le menu, seule et en rouge', () {
    final last = profileMenuBlocks[2].single;

    expect(last.label, NavLabel.signOut);
    expect(last.action, isA<SignOut>());
    expect(last.destructive, isTrue);

    // LE ROUGE EST UN ACCENT. `docs/design-system.md` : il perd son sens
    // des qu'il sert deux fois.
    final rouges = profileMenuBlocks
        .expand((block) => block)
        .where((entry) => entry.destructive);
    expect(rouges, hasLength(1));
  });

  test('chaque entrée mène quelque part de réel', () {
    for (final entry in profileMenuBlocks.expand((block) => block)) {
      switch (entry.action) {
        case OpenRoute(:final route):
          expect(
            routeForPath(route),
            isNotNull,
            reason: '${entry.label} mène à $route, route inconnue',
          );
        case OpenSite(:final page):
          expect(
            PublicSitePage.values,
            contains(page),
            reason: '${entry.label} visé une page inexistante',
          );
        case SignOut():
          break;
      }
    }
  });

  test('les trois documents légaux sont proposes', () {
    final pages = profileMenuBlocks
        .expand((block) => block)
        .map((entry) => entry.action)
        .whereType<OpenSite>()
        .map((action) => action.page)
        .toSet();

    expect(
      pages,
      containsAll(<PublicSitePage>[
        PublicSitePage.privacy,
        PublicSitePage.legal,
        PublicSitePage.terms,
      ]),
    );
  });
}
