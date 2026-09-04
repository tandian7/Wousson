/// Lecture du lien de reinitialisation de mot de passe.
///
/// Le courriel mene a `/reset-password?token_hash=...&type=recovery`. Rien
/// n'est verifie ici : le jeton est simplement extrait, puis transmis a
/// l'Edge Function qui, elle, le verifie. Voir ADR-014.
library;

/// Le seul type de jeton que cet ecran accepte.
const String _typeAttendu = 'recovery';

/// Jeton de reinitialisation porte par [uri], ou `null`.
///
/// LE TYPE COMPTE AUTANT QUE LE JETON. GoTrue emet le meme genre de
/// condensat pour un changement d'adresse, une invitation ou une
/// confirmation. Sans ce controle, l'ecran demanderait un nouveau mot de
/// passe puis se ferait refuser par le serveur, apres coup.
String? recoveryTokenIn(Uri uri) {
  if (uri.queryParameters['type'] != _typeAttendu) return null;
  final jeton = uri.queryParameters['token_hash']?.trim();
  return (jeton == null || jeton.isEmpty) ? null : jeton;
}
