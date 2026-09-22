/// Les pages publiques de Wousson, et comment les ouvrir.
///
/// L'application ne porte aucun de ces textes : le guide, le centre d'aide,
/// la presentation et le legal vivent dans `apps/web`. Les recopier ici
/// donnerait deux versions du meme texte, dont celle du magasin
/// d'applications resterait fausse jusqu'a la prochaine livraison.
///
/// Les chemins sont ceux d'`APP_DOC_LINKS` dans
/// `apps/web/src/content/site.ts`, et `public_site_parity_test.dart` echoue
/// si les deux divergent.
library;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../config/app_config.dart';
import '../i18n/app_language.dart';
import '../i18n/language_controller.dart';

/// Une page du site public. Le chemin peut porter une ancre.
enum PublicSitePage {
  guide('/guide', 'Guide d’utilisation'),
  help('/centre-aide', 'Centre d’aide'),
  resources('/ressources', 'Aide et support'),
  about('/a-propos', 'A propos de Wousson'),
  contact('/a-propos#contact', 'Contact'),
  legal('/informations-legales/mentions-legales', 'Mentions légales'),
  privacy('/informations-legales/confidentialite', 'Confidentialité'),
  terms('/informations-legales/conditions-generales', 'Conditions générales');

  const PublicSitePage(this.path, this.label);

  final String path;
  final String label;
}

/// Pourquoi une ouverture n'a pas abouti.
enum PublicSiteFailure {
  /// `PUBLIC_SITE_URL` est vide ou n'est pas une adresse absolue.
  notConfigured,

  /// Le systeme n'a ouvert aucun navigateur.
  notOpened,
}

/// Acces au site public.
///
/// `opener` est injectable : un test de widget ne peut pas traverser le
/// systeme d'exploitation, mais il doit pouvoir verifier vers quelle
/// adresse un bouton mene et que l'echec se dit.
class PublicSite {
  const PublicSite({
    String? baseUrl,
    Future<bool> Function(Uri)? opener,
    this.language = AppLanguage.fr,
  }) : _baseUrl = baseUrl ?? AppConfig.publicSiteUrl,
       _opener = opener ?? _launch;

  /// La langue des pages ouvertes. Le site anglais a les memes chemins,
  /// sous `/en` (ADR-022) : un seul prefixe, aucune table a tenir.
  final AppLanguage language;

  final String _baseUrl;
  final Future<bool> Function(Uri) _opener;

  /// Adresse complete d'une page, ou `null` si le site n'est pas configure.
  ///
  /// Une base vide ou relative ne donne pas une URL a moitie valable : elle
  /// n'en donne pas. Mieux vaut un bouton qui explique qu'un bouton qui
  /// ouvre une page blanche.
  Uri? uriFor(PublicSitePage page) {
    final base = Uri.tryParse(_baseUrl);
    if (base == null || !base.isAbsolute || base.host.isEmpty) return null;
    final prefix = language == AppLanguage.fr ? '' : '/${language.code}';
    return base.resolve('$prefix${page.path}');
  }

  /// Ouvre une page dans le navigateur. `null` en cas de succes.
  Future<PublicSiteFailure?> open(PublicSitePage page) async {
    final uri = uriFor(page);
    if (uri == null) return PublicSiteFailure.notConfigured;

    try {
      final opened = await _opener(uri);
      return opened ? null : PublicSiteFailure.notOpened;
    } on Object catch (error) {
      // Une plateforme peut lever plutot que retourner faux ; pour
      // l'utilisateur les deux disent la meme chose.
      debugPrint('PublicSite: ouverture refusée pour $uri ($error)');
      return PublicSiteFailure.notOpened;
    }
  }

  /// Ce qu'on affiche quand l'ouverture echoue.
  ///
  /// L'ADRESSE EST DONNEE : sans navigateur par defaut, savoir ou aller
  /// vaut mieux qu'apprendre que ca n'a pas marche.
  String explain(PublicSiteFailure failure, PublicSitePage page) {
    final address = uriFor(page)?.toString();

    return switch (failure) {
      PublicSiteFailure.notConfigured =>
        'L’adresse du site Wousson n’est pas configurée dans cette '
            'installation. Signalez-le au responsable de votre '
            'organisation.',
      PublicSiteFailure.notOpened when address != null =>
        'Le navigateur ne s’est pas ouvert. La page reste accessible a '
            'l’adresse $address',
      PublicSiteFailure.notOpened =>
        'Le navigateur ne s’est pas ouvert. Réessayez.',
    };
  }

  /// UNE SEULE FENETRE, REUTILISEE. Chaque page ouvrait un onglet neuf :
  /// consulter le guide puis l aide puis les mentions en laissait trois
  /// derriere soi, et il fallait les fermer un par un.
  ///
  /// Sur telephone, la vue integree garde l utilisateur dans
  /// l application : il revient d un geste, sans passer par le
  /// selecteur d applications. Sur le Web,  nomme la
  /// fenetre : le second lien remplace le contenu du premier onglet au
  /// lieu d en ajouter un.
  static Future<bool> _launch(Uri url) => launchUrl(
    url,
    mode: LaunchMode.inAppBrowserView,
    webOnlyWindowName: 'wousson_site',
  );
}

/// Le site dans la langue de l'application : qui lit Wousson en anglais
/// n'ouvre pas une aide en francais.
final publicSiteProvider = Provider<PublicSite>(
  (ref) => PublicSite(language: ref.watch(languageProvider)),
);
