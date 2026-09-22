import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wousson/app/shell/navigation_layout.dart';
import 'package:wousson/app/theme/wousson_theme.dart';
import 'package:wousson/core/i18n/l10n.dart';
import 'package:wousson/core/links/public_site.dart';
import 'package:wousson/l10n/generated/app_localizations.dart';
import 'package:wousson/shared/widgets/wousson_site_link.dart';

/// Les renvois vers le site public.
///
/// CE QUI EST VERIFIE ICI, C'EST L'ECHEC. Le succes se voit : un navigateur
/// s'ouvre. L'echec ne se voit que si l'ecran le dit, sinon la pression
/// semble n'avoir aucun effet.
Widget host(Widget child, PublicSite site) => ProviderScope(
  overrides: [publicSiteProvider.overrideWithValue(site)],
  child: MaterialApp(
    locale: const Locale('fr'),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    theme: WoussonTheme.light,
    home: Scaffold(body: ListView(children: <Widget>[child])),
  ),
);

void main() {
  const guide = SiteEntry(
    page: PublicSitePage.guide,
    label: NavLabel.userGuide,
    icon: Icons.menu_book_outlined,
  );

  const link = WoussonSiteLink(entry: guide);

  testWidgets('la pression ouvre la page attendue', (tester) async {
    final ouvertes = <Uri>[];

    await tester.pumpWidget(
      host(
        link,
        PublicSite(
          baseUrl: 'https://wousson.com',
          opener: (uri) async {
            ouvertes.add(uri);
            return true;
          },
        ),
      ),
    );

    await tester.tap(find.text('Guide d’utilisation'));
    await tester.pumpAndSettle();

    expect(ouvertes.single.toString(), 'https://wousson.com/guide');
    expect(find.text('Page non ouverte'), findsNothing);
  });

  testWidgets('un échec s’affiche, avec l’adresse', (tester) async {
    await tester.pumpWidget(
      host(
        link,
        PublicSite(baseUrl: 'https://wousson.com', opener: (_) async => false),
      ),
    );

    await tester.tap(find.text('Guide d’utilisation'));
    await tester.pumpAndSettle();

    expect(find.text('Page non ouverte'), findsOneWidget);
    expect(
      find.textContaining('https://wousson.com/guide'),
      findsOneWidget,
      reason: 'la page doit rester joignable à la main',
    );
  });

  testWidgets('un site non configuré le dit, sans inventer une URL', (
    tester,
  ) async {
    await tester.pumpWidget(
      host(link, PublicSite(baseUrl: '', opener: (_) async => true)),
    );

    await tester.tap(find.text('Guide d’utilisation'));
    await tester.pumpAndSettle();

    expect(find.textContaining('n’est pas configurée'), findsOneWidget);
    expect(find.textContaining('https://'), findsNothing);
  });

  testWidgets('un groupe rend toutes ses entrées', (tester) async {
    await tester.pumpWidget(
      host(
        const WoussonSiteLinkGroup(entries: SiteSections.legal),
        PublicSite(baseUrl: 'https://wousson.com', opener: (_) async => true),
      ),
    );

    for (final entry in SiteSections.legal) {
      expect(
        find.text(entry.label.of(lookupAppLocalizations(const Locale('fr')))),
        findsOneWidget,
      );
    }
  });

  testWidgets('une ancre est conservée dans l’adresse ouverte', (tester) async {
    // `contact` vise une section de la page A propos. Les documents
    // legaux, eux, ont chacun leur page depuis qu'ils ne sont plus
    // empiles : leur chemin ne porte plus d'ancre.
    final ouvertes = <Uri>[];

    await tester.pumpWidget(
      host(
        const WoussonSiteLink(
          entry: SiteEntry(
            page: PublicSitePage.contact,
            label: NavLabel.contact,
            icon: Icons.mail_outline,
          ),
        ),
        PublicSite(
          baseUrl: 'https://wousson.com',
          opener: (uri) async {
            ouvertes.add(uri);
            return true;
          },
        ),
      ),
    );

    await tester.tap(find.text('Contact'));
    await tester.pumpAndSettle();

    expect(ouvertes.single.toString(), 'https://wousson.com/a-propos#contact');
  });

  testWidgets('un document légal ouvre sa propre page', (tester) async {
    final ouvertes = <Uri>[];

    await tester.pumpWidget(
      host(
        const WoussonSiteLink(
          entry: SiteEntry(
            page: PublicSitePage.privacy,
            label: NavLabel.privacy,
            icon: Icons.privacy_tip_outlined,
          ),
        ),
        PublicSite(
          baseUrl: 'https://wousson.com',
          opener: (uri) async {
            ouvertes.add(uri);
            return true;
          },
        ),
      ),
    );

    await tester.tap(find.text('Confidentialité'));
    await tester.pumpAndSettle();

    expect(
      ouvertes.single.toString(),
      'https://wousson.com/informations-legales/confidentialite',
    );
  });
}
