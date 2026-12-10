import 'package:url_launcher/url_launcher.dart';

/// Joindre l'editeur : WhatsApp ou telephone.
///
/// LE NUMERO EST CELUI DU SITE PUBLIC (`PUBLISHER.whatsapp` dans
/// `apps/web/src/content/legal.ts`), et `publisher_contact_parity_test.dart`
/// echoue si les deux divergent. Un client dont l'essai s'acheve ne doit
/// pas tomber sur un numero abandonne.
abstract final class PublisherContact {
  const PublisherContact._();

  /// Au format international, sans espace.
  static const String phone = '+33753039497';

  /// Une conversation WhatsApp ouverte sur [message].
  static Uri whatsapp(String message) => Uri.https(
    'wa.me',
    '/${phone.replaceFirst('+', '')}',
    <String, String>{'text': message},
  );

  /// Un appel au numero de l'editeur.
  static Uri call() => Uri(scheme: 'tel', path: phone);

  /// Ouvre [uri] hors de l'application. `false` si rien ne s'est ouvert.
  static Future<bool> open(Uri uri) async {
    try {
      return await launchUrl(uri, mode: LaunchMode.externalApplication);
    } on Object {
      return false;
    }
  }
}
