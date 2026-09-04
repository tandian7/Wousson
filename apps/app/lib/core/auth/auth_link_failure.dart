/// Lecture des echecs de lien d'authentification.
///
/// Supabase ne renvoie pas l'utilisateur sur une page d'erreur a lui : il
/// le ramene sur l'application, la raison en parametres d'adresse. Sans
/// lecture de ces parametres, l'application ne voit qu'une adresse
/// inconnue et l'utilisateur ne sait pas ce qui a echoue.
library;

/// Code d'echec porte par [uri], ou `null` si le lien n'a pas echoue.
///
/// Le flux PKCE le pose en parametres de requete, le flux implicite dans
/// le fragment. Les deux sont lus : ce choix appartient a des reglages
/// serveur, pas au client.
String? authLinkFailure(Uri uri) {
  final fromQuery = _codeIn(uri.queryParameters);
  if (fromQuery != null) return fromQuery;

  if (uri.fragment.isEmpty) return null;
  try {
    return _codeIn(Uri.splitQueryString(uri.fragment));
  } on FormatException {
    // Un fragment qui n'est pas une liste de parametres : rien a y lire.
    return null;
  }
}

String? _codeIn(Map<String, String> parameters) {
  final code = parameters['error_code'] ?? parameters['error'];
  return code == null || code.isEmpty ? null : code;
}

/// Message affichable pour un code d'echec.
///
/// `otp_expired` couvre deux situations que GoTrue ne distingue pas : le
/// delai depasse, et le lien deja consomme -- une nouvelle demande annule
/// la precedente, et certains antivirus de messagerie ouvrent le lien
/// avant le destinataire.
String authLinkFailureMessage(String code) => switch (code) {
  'otp_expired' =>
    'Ce lien a expire ou a deja servi. Demandez-en un nouveau ci-dessous.',
  'access_denied' =>
    'Ce lien n est plus valable. Demandez-en un nouveau ci-dessous.',
  _ => 'Ce lien n a pas pu etre utilise. Demandez-en un nouveau ci-dessous.',
};
