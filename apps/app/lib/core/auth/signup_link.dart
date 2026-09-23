/// Lecture du lien de confirmation d'une inscription.
///
/// Le courriel mene a `/confirm-signup?token_hash=...&type=signup`. Rien
/// n'est verifie ici : le jeton est transmis a `confirm-signup`, qui le
/// verifie cote serveur (ADR-023).
library;

/// Le seul type de jeton que cet ecran accepte. Une reinitialisation ou un
/// changement d'adresse portent un condensat de la meme forme.
const String _typeAttendu = 'signup';

/// Jeton d'inscription porte par [uri], ou `null`.
String? signupTokenIn(Uri uri) {
  if (uri.queryParameters['type'] != _typeAttendu) return null;
  final jeton = uri.queryParameters['token_hash']?.trim();
  return (jeton == null || jeton.isEmpty) ? null : jeton;
}
