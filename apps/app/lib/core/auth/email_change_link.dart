/// Lecture du lien de confirmation d'un changement d'adresse.
///
/// Le courriel mene a `/confirm-email?token_hash=...&type=email_change`.
/// Rien n'est verifie ici : le jeton est simplement extrait, puis transmis a
/// l'Edge Function qui, elle, le verifie. Voir ADR-017.
library;

/// Le seul type de jeton que cet ecran accepte.
const String _typeAttendu = 'email_change';

/// Jeton de changement d'adresse porte par [uri], ou `null`.
///
/// LE TYPE COMPTE AUTANT QUE LE JETON. GoTrue emet le meme genre de
/// condensat pour une reinitialisation, une invitation ou une confirmation.
/// Sans ce controle, l'ecran annoncerait un changement d'adresse puis se
/// ferait refuser par le serveur, apres coup.
String? emailChangeTokenIn(Uri uri) {
  if (uri.queryParameters['type'] != _typeAttendu) return null;
  final jeton = uri.queryParameters['token_hash']?.trim();
  return (jeton == null || jeton.isEmpty) ? null : jeton;
}
