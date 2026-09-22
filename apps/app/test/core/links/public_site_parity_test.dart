import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wousson/core/i18n/app_language.dart';
import 'package:wousson/core/i18n/l10n.dart';
import 'package:wousson/core/links/public_site.dart';

/// Contrat entre l'application et le site public.
///
/// POURQUOI CE TEST EXISTE. Depuis que le guide, le centre d'aide, la
/// presentation et les mentions legales ne sont plus recopies dans
/// l'application, les boutons qui y menent sont des URL ecrites a la main.
/// Une route renommee dans `apps/web` ne casse rien a la compilation : elle
/// produit une page 404 chez le client, sur l'ecran ou il cherchait de
/// l'aide.
///
/// Le test lit le fichier du site plutot que de recopier ses chemins : une
/// troisieme copie de la meme liste n'aurait rien prouve.
void main() {
  test('les chemins du site sont ceux que Flutter ouvre', () {
    final source = File('${Directory.current.path}/../web/src/content/site.ts');

    expect(
      source.existsSync(),
      isTrue,
      reason:
          'apps/web/src/content/site.ts est introuvable depuis ${source.path}',
    );

    final links = _appDocLinks(source.readAsStringSync());

    expect(
      links,
      isNotEmpty,
      reason: 'APP_DOC_LINKS n’a pas pu être lu dans site.ts',
    );

    // Meme jeu de pages des deux cotes : ni page du site oubliee par
    // l'application, ni bouton Flutter qui mene nulle part.
    expect(
      PublicSitePage.values.map((page) => page.name).toSet(),
      links.keys.toSet(),
    );

    for (final page in PublicSitePage.values) {
      expect(
        page.path,
        links[page.name],
        reason: 'PublicSitePage.${page.name} ne pointe pas ou le site l’attend',
      );
    }
  });

  test('chaque page produit une adresse absolue', () {
    const site = PublicSite(baseUrl: 'https://wousson.com');

    for (final page in PublicSitePage.values) {
      final uri = site.uriFor(page);
      expect(uri, isNotNull, reason: page.name);
      // `isAbsolute` est faux des qu'une ancre est presente : la propriete
      // Dart exclut les fragments. C'est le schema et l'hote qui disent ce
      // qu'on veut verifier ici.
      expect(uri!.scheme, 'https', reason: page.name);
      expect(uri.host, 'wousson.com', reason: page.name);
      // Le chemin peut porter une ancre : elle doit survivre a la
      // resolution, sans quoi « Confidentialite » ouvrirait le haut de la
      // page legale au lieu de sa section.
      expect(
        'https://wousson.com${page.path}',
        uri.toString(),
        reason: page.name,
      );
    }
  });

  test('chaque page légale existe côté site', () {
    final legal = File(
      '${Directory.current.path}/../web/src/content/legal.ts',
    ).readAsStringSync();
    final documents = RegExp(
      r"slug: '([a-z-]+)'",
    ).allMatches(legal).map((m) => m.group(1)).toSet();

    // Les quatre documents ont chacun leur page depuis qu'ils ne sont plus
    // empiles : un lien Flutter vise un SEGMENT, plus une ancre. Un
    // document renomme cote site laisserait ce lien sur une 404.
    var checked = 0;
    for (final page in PublicSitePage.values) {
      if (!page.path.startsWith('/informations-legales/')) continue;

      final segment = Uri.parse(page.path).pathSegments.last;
      expect(
        documents,
        contains(segment),
        reason:
            'PublicSitePage.${page.name} vise /$segment, absent de legal.ts',
      );
      checked += 1;
    }

    expect(
      checked,
      3,
      reason: 'trois pages légales sont ouvertes depuis l’application',
    );
  });

  test('en anglais, chaque page ouvre sa version anglaise', () {
    // Le site anglais a les memes chemins sous `/en` (ADR-022), ancre
    // comprise.
    const site = PublicSite(
      baseUrl: 'https://wousson.com',
      language: AppLanguage.en,
    );

    for (final page in PublicSitePage.values) {
      expect(
        site.uriFor(page).toString(),
        'https://wousson.com/en${page.path}',
        reason: page.name,
      );
    }
  });

  test('le site anglais existe pour chaque page ouverte', () {
    // Une page ouverte en anglais qui n'aurait pas sa route `/en` mènerait
    // à une 404. Les routes anglaises sont des dossiers : on les cherche.
    final racine = '${Directory.current.path}/../web/src/app/(en)/en';
    for (final page in PublicSitePage.values) {
      final chemin = Uri.parse(page.path).path;
      final segments = Uri.parse(chemin).pathSegments;
      final statique = Directory('$racine/${segments.first}');
      expect(statique.existsSync(), isTrue, reason: '/en$chemin');
    }
  });

  test('une base absente ou relative ne produit pas une demi-adresse', () {
    // Mieux vaut un bouton qui explique qu'un bouton qui ouvre une page
    // blanche : une configuration manquante doit se voir.
    for (final base in <String>['', '/centre-aide', 'wousson.com']) {
      final site = PublicSite(baseUrl: base);
      expect(
        site.uriFor(PublicSitePage.help),
        isNull,
        reason: 'base « $base »',
      );
    }
  });

  test('une ouverture refusée est rapportée, jamais avalée', () async {
    final refuse = PublicSite(
      baseUrl: 'https://wousson.com',
      opener: (_) async => false,
    );
    expect(
      await refuse.open(PublicSitePage.guide),
      PublicSiteFailure.notOpened,
    );

    final leve = PublicSite(
      baseUrl: 'https://wousson.com',
      opener: (_) async => throw StateError('aucun navigateur'),
    );
    expect(await leve.open(PublicSitePage.guide), PublicSiteFailure.notOpened);

    final absente = PublicSite(baseUrl: '', opener: (_) async => true);
    expect(
      await absente.open(PublicSitePage.guide),
      PublicSiteFailure.notConfigured,
    );
  });

  test('l’adresse figure dans le message d’échec', () {
    const site = PublicSite(baseUrl: 'https://wousson.com');

    expect(
      site.explain(
        PublicSiteFailure.notOpened,
        PublicSitePage.legal,
        lookupAppLocalizations(const Locale('fr')),
      ),
      contains('https://wousson.com/informations-legales'),
    );
  });

  test('la page ouverte est bien celle demandee', () async {
    final ouvertes = <Uri>[];
    final site = PublicSite(
      baseUrl: 'https://wousson.com',
      opener: (uri) async {
        ouvertes.add(uri);
        return true;
      },
    );

    expect(await site.open(PublicSitePage.help), isNull);
    expect(ouvertes.single.toString(), 'https://wousson.com/centre-aide');
  });
}

/// Lit `APP_DOC_LINKS` dans `site.ts`.
///
/// Une lecture textuelle suffit : la constante est un objet plat de chaines
/// litterales, et le test echoue bruyamment si sa forme change.
Map<String, String> _appDocLinks(String source) {
  final block = RegExp(
    r'export const APP_DOC_LINKS = \{(.*?)\}',
    dotAll: true,
  ).firstMatch(source);

  if (block == null) return const <String, String>{};

  final entries = RegExp(r"(\w+):\s*'([^']+)'");

  return <String, String>{
    for (final entry in entries.allMatches(block.group(1)!))
      entry.group(1)!: entry.group(2)!,
  };
}
