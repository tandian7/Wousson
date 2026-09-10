/// Ce qu'une erreur serveur veut dire pour la personne devant l'ecran.
///
/// CONSTAT D'AUDIT L-2. Vingt-neuf ecrans interpolaient l'exception entiere
/// dans leur message : « La depense n a pas pu etre enregistree.
/// PostgrestException(message: new row violates row-level security policy
/// for table "expenses", code: 42501, details: Failing row contains (...)) ».
/// Deux problemes dans la meme ligne. L'exploitant ne comprend rien, et le
/// champ `details` de PostgreSQL recopie la ligne refusee -- donc des
/// valeurs reelles -- a l'ecran.
///
/// LA REGLE TIENT EN UNE PHRASE : un message ecrit par une fonction de ce
/// projet s'affiche, un message ecrit par PostgreSQL se remplace. Ce n'est
/// pas le code SQLSTATE qui les separe -- `42501` porte aussi bien un refus
/// RLS anonyme que « abonnement echu : la saisie est suspendue », et perdre
/// la seconde phrase priverait l'exploitant de la seule information qui lui
/// permette d'agir. Voir [_ecritParPostgres] pour ce qui les distingue.
library;

import 'package:supabase_flutter/supabase_flutter.dart' as supabase;

/// Nature d'un echec, du point de vue de l'utilisateur.
enum FailureKind {
  /// Le serveur a refuse : ce n'est pas permis a ce compte.
  forbidden,

  /// La saisie ne convient pas.
  validation,

  /// Une regle metier s'y oppose, et le serveur explique laquelle.
  businessRule,

  /// Quelque chose existe deja, ou a change entre-temps.
  conflict,

  /// La ressource visee n'existe pas ou plus.
  missing,

  /// Le reseau n'a pas repondu.
  network,

  /// Tout le reste.
  server,
}

/// Un echec traduit : ce qu'on montre, et ce qu'on garde pour le support.
class Failure {
  const Failure({
    required this.kind,
    required this.message,
    required this.technical,
  });

  final FailureKind kind;

  /// Destine a l'ecran. Ne contient jamais de detail d'implementation.
  final String message;

  /// Destine au diagnostic. Ne s'affiche que replie, dans le champ
  /// `details` de `WoussonErrorState`, ou il est disponible sans etre
  /// impose.
  final String technical;
}

/// Traduit une erreur en quelque chose de lisible.
///
/// `action` decrit au passe ce qui a echoue -- « La depense n a pas pu etre
/// enregistree. » -- ponctuation comprise. Le message final le reprend et y
/// ajoute la cause, jamais la trace.
Failure describeFailure(Object error, {required String action}) {
  final technical = error.toString();

  if (error is supabase.PostgrestException) {
    return _depuisPostgrest(error, action, technical);
  }

  if (error is supabase.AuthApiException) {
    return Failure(
      kind: FailureKind.forbidden,
      message: error.message,
      technical: technical,
    );
  }

  // UNE EDGE FUNCTION DE CE PROJET ECRIT POUR ETRE LUE. « PayPal ne regle
  // pas en GNF. Aucun tarif n'est publie dans une devise qu'il accepte. »
  // Le remplacer par « Reessayez » priverait le responsable de la seule
  // information qui lui permette d'agir. Meme regle que pour les messages
  // ecrits par nos fonctions PostgreSQL : voir [_ecritParPostgres].
  if (error is supabase.FunctionException) {
    final details = error.details;
    final message = details is Map ? details['error'] : details;

    return Failure(
      kind: error.status == 403
          ? FailureKind.forbidden
          : error.status >= 500
          ? FailureKind.server
          : FailureKind.businessRule,
      message: message is String && message.isNotEmpty
          ? message
          : '$action Le service n a pas repondu.',
      technical: technical,
    );
  }

  if (error is supabase.StorageException) {
    return Failure(
      kind: FailureKind.server,
      message: '$action Le fichier n a pas pu etre traite.',
      technical: technical,
    );
  }

  // LE RESEAU EST LE CAS LE PLUS FREQUENT SUR LE TERRAIN, et le seul ou
  // reessayer a un sens immediat. Le dire vaut mieux que « erreur
  // inattendue » : l'utilisateur sait alors qu'il doit chercher du reseau,
  // pas un responsable.
  if (error is supabase.AuthRetryableFetchException || _reseau(technical)) {
    return Failure(
      kind: FailureKind.network,
      message:
          '$action Le serveur n est pas joignable. Verifiez votre '
          'connexion, puis reessayez.',
      technical: technical,
    );
  }

  return _inattendu(action, technical);
}

bool _reseau(String technical) =>
    technical.contains('SocketException') ||
    technical.contains('ClientException') ||
    technical.contains('HandshakeException') ||
    technical.contains('TimeoutException') ||
    technical.contains('Failed host lookup');

Failure _inattendu(String action, String technical) => Failure(
  kind: FailureKind.server,
  message: '$action Reessayez ; si cela se reproduit, signalez-le a Wousson.',
  technical: technical,
);

/// Reconnait un message que PostgreSQL a redige lui-meme.
///
/// DEUX INDICES, ET ILS SUFFISENT.
///
/// PostgreSQL met entre guillemets doubles tout nom d'objet qu'il cite :
/// `new row violates row-level security policy for table "expenses"`,
/// `duplicate key value violates unique constraint "invitations_email_key"`,
/// `null value in column "amount" of relation "sales"`. Les fonctions de ce
/// projet n'ecrivent jamais de guillemet double -- elles parlent francais et
/// ne nomment aucune table.
///
/// Restent les rares messages sans nom d'objet : `permission denied to set
/// role`, `numeric field overflow`. D'ou la seconde liste, celle de leurs
/// amorces.
///
/// SE TROMPER DANS UN SENS COUTE UNE PHRASE VAGUE ; dans l'autre, un nom de
/// table. C'est pourquoi le doute penche vers le remplacement.
bool _ecritParPostgres(String message) {
  if (message.contains('"')) return true;

  const amorces = <String>[
    'permission denied',
    'must be owner',
    'does not exist',
    'already exists',
    'violates',
    'invalid input syntax',
    'value too long',
    'out of range',
    'overflow',
    'division by zero',
    'could not',
    'no rows',
    'json object requested',
    'stack depth',
    'canceling statement',
    'deadlock detected',
  ];
  final bas = message.toLowerCase();
  return amorces.any(bas.contains);
}

Failure _depuisPostgrest(
  supabase.PostgrestException error,
  String action,
  String technical,
) {
  final kind = _kindPour(error.code);

  // LE MESSAGE DU PROJET PASSE TEL QUEL : c'est la seule information qui
  // permette a l'exploitant de faire quelque chose. « dernier responsable
  // actif : nommez-en un autre », « abonnement echu : la saisie est
  // suspendue », « ce reglement porterait le total encaisse au-dela du
  // montant de la vente ». Aucune reformulation generique ne les remplace.
  if (!_ecritParPostgres(error.message)) {
    return Failure(kind: kind, message: error.message, technical: technical);
  }

  return Failure(
    kind: kind,
    message: switch (kind) {
      FailureKind.forbidden =>
        'Vous n avez pas le droit d effectuer cette operation.',
      FailureKind.conflict => '$action Cet enregistrement existe deja.',
      FailureKind.missing =>
        '$action L element vise n existe pas, ou il est encore rattache a '
            'autre chose.',
      FailureKind.validation => '$action Une valeur saisie ne convient pas.',
      FailureKind.businessRule => '$action Une regle de gestion s y oppose.',
      _ => _inattendu(action, technical).message,
    },
    technical: technical,
  );
}

FailureKind _kindPour(String? code) => switch (code) {
  // Refus RLS, refus de privilege, ou garde d'autorisation du projet.
  '42501' || '28000' || '42P01' || '42883' => FailureKind.forbidden,

  // Unicite.
  '23505' => FailureKind.conflict,

  // Cle etrangere, ou ligne attendue et absente.
  '23503' || 'PGRST116' => FailureKind.missing,

  // Contrainte de controle : une regle de gestion inscrite dans le schema.
  '23514' || 'check_violation' => FailureKind.businessRule,

  // Valeur absente, hors format, ou hors bornes.
  '23502' ||
  '22023' ||
  '22P02' ||
  '22007' ||
  '22008' ||
  '22003' ||
  '22001' => FailureKind.validation,

  _ => FailureKind.server,
};
