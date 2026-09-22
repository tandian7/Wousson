import '../../../core/i18n/l10n.dart';
import '../../../core/permissions/roles.dart';

/// Etat d'une invitation.
///
/// Correspond aux valeurs autorisees par la contrainte de la table
/// `public.invitations`.
enum InvitationStatus {
  pending('pending'),
  accepted('accepted'),
  revoked('revoked'),
  expired('expired');

  const InvitationStatus(this.wireName);

  final String wireName;

  String labelIn(AppLocalizations l) => switch (this) {
    InvitationStatus.pending => l.invStatusPending,
    InvitationStatus.accepted => l.invStatusAccepted,
    InvitationStatus.revoked => l.invStatusRevoked,
    InvitationStatus.expired => l.invStatusExpired,
  };

  static InvitationStatus? tryParse(String? value) {
    if (value == null) return null;
    for (final status in InvitationStatus.values) {
      if (status.wireName == value) return status;
    }
    return null;
  }
}

/// Une invitation a rejoindre une organisation.
///
/// Le jeton n'y figure pas : il n'est retourne qu'une fois, a la creation,
/// et seule son empreinte est conservee en base. Cette classe ne peut donc
/// pas le divulguer, y compris si elle etait serialisee par erreur.
class Invitation {
  const Invitation({
    required this.id,
    required this.email,
    required this.role,
    required this.status,
    required this.createdAt,
    required this.expiresAt,
    this.farmId,
    this.invitedByName,
  });

  factory Invitation.fromRow(Map<String, Object?> row) {
    final inviter = row['invited_by'];
    final fields = inviter is Map<String, Object?> ? inviter : null;

    return Invitation(
      id: row['id']! as String,
      email: row['email']! as String,
      role: OrgRole.tryParse(row['role'] as String?),
      status: InvitationStatus.tryParse(row['status'] as String?),
      createdAt:
          DateTime.tryParse(row['created_at'] as String? ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0),
      expiresAt:
          DateTime.tryParse(row['expires_at'] as String? ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0),
      farmId: row['farm_id'] as String?,
      invitedByName: fields?['full_name'] as String?,
    );
  }

  final String id;
  final String email;
  final OrgRole? role;
  final InvitationStatus? status;
  final DateTime createdAt;
  final DateTime expiresAt;
  final String? farmId;
  final String? invitedByName;

  /// L'invitation a-t-elle depasse sa date, sans que le serveur ne l'ait
  /// encore marquee ?
  ///
  /// Le statut ne bascule en `expired` qu'a la premiere tentative
  /// d'acceptation. L'interface, elle, doit le dire tout de suite.
  bool isExpiredAt(DateTime now) =>
      status == InvitationStatus.pending && !expiresAt.isAfter(now);

  /// Peut-elle encore etre revoquee ?
  bool canBeRevokedAt(DateTime now) =>
      status == InvitationStatus.pending && expiresAt.isAfter(now);

  /// Etat affichable, expiration implicite comprise.
  String labelAt(DateTime now, AppLocalizations l) => isExpiredAt(now)
      ? InvitationStatus.expired.labelIn(l)
      : (status?.labelIn(l) ?? '');
}

/// Resultat de la creation d'une invitation.
///
/// Porte le jeton en clair QUAND LE COURRIEL N'EST PAS PARTI, et lui seul :
/// un jeton qui a deja voyage par courriel n'a aucune raison de repasser
/// par une reponse HTTP, ou il finirait dans un journal d'intermediaire.
class IssuedInvitation {
  const IssuedInvitation({
    required this.invitationId,
    required this.email,
    required this.expiresAt,
    this.token,
    this.deliveredByEmail = false,
    this.acceptUrl,
    this.deliveryProblem,
    this.deliveryNote,
  });

  final String invitationId;
  final String email;

  /// Jeton en clair, ou `null`.
  ///
  /// NUL QUAND LE COURRIEL EST PARTI, et c'est le contrat du serveur depuis
  /// l'audit API-2. Le declarer obligatoire faisait echouer la lecture de la
  /// reponse sur le chemin NOMINAL : l'invitation etait envoyee, le client
  /// levait une exception en la relisant, et son repli recreait tout une
  /// seconde fois en annoncant un envoi manque.
  final String? token;

  final DateTime expiresAt;

  /// Le courriel est-il reellement parti ?
  ///
  /// Le SMTP par defaut de Supabase est fortement limite. Quand l'envoi
  /// echoue, le lien reste affiche pour transmission manuelle.
  ///
  /// CE BOOLEEN A DEJA MENTI. Le repli appelait `generateLink`, qui
  /// FABRIQUE un lien sans envoyer le moindre courriel, et marquait
  /// pourtant l'invitation comme delivree. Le responsable attendait un
  /// message qui ne partait jamais.
  final bool deliveredByEmail;

  /// Pourquoi le courriel n'est pas parti. `null` quand il est parti.
  ///
  /// L'INVITATION EXISTE DANS LES DEUX CAS. Creer l'invitation est le
  /// geste utile ; l'envoyer est un confort. Distinguer un quota atteint
  /// d'une panne SMTP dit au responsable s'il doit reessayer plus tard ou
  /// transmettre le lien a la main.
  final InvitationError? deliveryProblem;

  /// Ce que le serveur de courriel a repondu, mot pour mot.
  ///
  /// TECHNIQUE, ET ASSUME. « 550 Sender address rejected » ne se traduit
  /// pas en francais courant sans perdre ce qui permet d'agir. La phrase
  /// est montree telle quelle, sous le message lisible, a un
  /// administrateur qui regle une configuration.
  final String? deliveryNote;

  final String? acceptUrl;
}

/// Ce qui a empeche une invitation d'aboutir, ou son courriel de partir.
///
/// UN MESSAGE UNIQUE OBLIGE A DEVINER. « Adresse deja membre » se corrige
/// en changeant l'adresse ; « quota de courriels atteint » se contourne en
/// copiant le lien ; « service non configure » n'est pas l'affaire de
/// l'utilisateur. Trois reactions differentes derriere un seul texte
/// laissaient le responsable sans conduite a tenir.
///
/// Les codes sont ceux que rend la fonction `invite-user`.
enum InvitationError {
  unauthenticated('unauthenticated'),
  forbidden('forbidden'),
  invalidEmail('invalid_email'),
  invalidRequest('invalid_request'),
  alreadyMember('already_member'),

  /// L'invitation existe, le courriel n'est pas parti : quota atteint.
  emailRateLimited('email_rate_limited'),

  /// L'invitation existe, le courriel n'est pas parti : SMTP, reseau, ou
  /// fonction indisponible.
  emailNotSent('email_not_sent'),

  /// Le relais a refuse le message : SMTP du projet absent ou mal regle,
  /// ou modele « Invite user » que le moteur ne sait pas rendre.
  ///
  /// SE CORRIGE DANS LE TABLEAU DE BORD, pas dans l'application. Le dire
  /// evite de chercher la panne du cote de l'invitation, qui est bien
  /// creee.
  emailProviderRefused('email_provider_refused'),

  /// La cle serveur a ete refusee par le service d'authentification.
  emailKeyRejected('email_key_rejected'),

  /// L'adresse d'arrivee du lien n'est pas dans la liste du projet.
  emailLinkRefused('email_link_refused'),

  /// Un secret serveur manque. Rien que l'utilisateur puisse corriger.
  misconfigured('misconfigured'),

  serverError('server_error');

  const InvitationError(this.wireName);

  final String wireName;

  /// `null` quand il n'y a pas de probleme, le courriel est parti.
  static InvitationError? fromCode(String? code) {
    if (code == null) return null;
    for (final value in values) {
      if (value.wireName == code) return value;
    }
    return InvitationError.serverError;
  }
}

/// Echec metier d'une invitation, formule pour l'utilisateur.
/// L appel a-t-il echoue AVANT que quoi que ce soit ne soit cree ?
///
/// C EST LA CONDITION DU REPLI, et elle merite d etre exacte. Recreer
/// l invitation apres un appel qui avait deja abouti fait un doublon, le
/// 4 septembre 2026, deux organisations du meme nom sont nees ainsi.
///
/// Trois cas seulement laissent la creation entierement a faire :
///
///   * `0`   : aucune reponse. Reseau coupe, requete bloquee.
///   * `404` : la fonction n est pas deployee. Rien n a tourne.
///   * `503` : la fonction refuse faute de configuration, et elle le fait
///             avant le moindre appel a la base.
///
/// Tout le reste, adresse deja membre, role refuse, panne interne, veut
/// dire que la fonction a tourne. On ne rejoue pas.
bool nothingWasCreated(int status) =>
    status == 0 || status == 404 || status == 503;

class InvitationFailure implements Exception {
  const InvitationFailure(this.reason, this.message);

  /// Ce qui a echoue. L'ecran s'en sert pour dire quoi faire ensuite.
  final InvitationError reason;

  final String message;

  @override
  String toString() => message;
}

/// Ce qu'une invitation propose, avant d'etre acceptee.
///
/// L'ACCEPTATION EST LA DERNIERE ETAPE. L'ecran lit d'abord, compose son
/// formulaire de premiere inscription, et n'ecrit qu'a la validation.
/// Accepter des l'ouverture du lien consommait l'invitation de quelqu'un
/// qui n'avait encore ni nom ni mot de passe.
///
/// CES VALEURS SONT D'AFFICHAGE. L'acceptation ne recoit que le jeton et
/// relit tout depuis l'invitation : le navigateur ne peut donc pas
/// negocier son organisation, sa ferme ni son role en modifiant ce qu'il
/// vient de lire.
class InvitationPreview {
  const InvitationPreview({
    required this.email,
    required this.profileComplete,
    this.organizationName,
    this.role,
    this.farmName,
  });

  factory InvitationPreview.fromRow(Map<String, Object?> row) {
    return InvitationPreview(
      email: row['email']! as String,
      profileComplete: row['profile_complete'] == true,
      organizationName: row['organization_name'] as String?,
      role: OrgRole.tryParse(row['role'] as String?),
      farmName: row['farm_name'] as String?,
    );
  }

  /// Adresse invitee. Elle vient de l'invitation, pas de la saisie : le
  /// formulaire l'affiche sans la rendre modifiable.
  final String email;

  /// Le compte porte-t-il deja un nom ?
  ///
  /// Faux pour un compte cree par l'invitation : il lui faut le parcours
  /// complet, mot de passe compris. Vrai pour quelqu'un qui a deja un
  /// compte Wousson : il n'a qu'a confirmer.
  final bool profileComplete;

  final String? organizationName;
  final OrgRole? role;

  /// Ferme de rattachement, ou `null` pour un responsable.
  final String? farmName;
}

/// Ce qu'une invitation acceptee vient d'ouvrir.
///
/// Le nom de l'organisation vient du SERVEUR, pas du contexte recharge
/// ensuite : l'ecran de bienvenue affichait l'identifiant technique quand
/// le contexte n'etait pas encore revenu.
class AcceptedInvitation {
  const AcceptedInvitation({
    required this.organizationId,
    this.organizationName,
    this.role,
    this.farmId,
  });

  factory AcceptedInvitation.fromRow(Map<String, Object?> row) {
    return AcceptedInvitation(
      organizationId: row['organization_id']! as String,
      organizationName: row['organization_name'] as String?,
      role: OrgRole.tryParse(row['role'] as String?),
      farmId: row['farm_id'] as String?,
    );
  }

  final String organizationId;
  final String? organizationName;
  final OrgRole? role;

  /// Ferme de rattachement, ou `null` pour un responsable : il arbitre
  /// entre ses fermes plutot que d'en occuper une.
  final String? farmId;
}

/// Pourquoi une invitation n'a pas pu etre acceptee.
///
/// QUATRE REFUS, QUATRE CONDUITES. Une invitation expiree se redemande au
/// responsable ; une invitation deja utilisee veut dire qu'on est deja
/// membre et qu'il suffit de se connecter ; un compte deja engage ailleurs
/// se libere d'abord. Un message unique, « expiree ou deja utilisee »,
/// laissait l'invite sans rien a tenter.
///
/// [unknownOrOtherAccount] confond volontairement le jeton inconnu et le
/// jeton d'autrui : distinguer les deux dirait a qui essaie des jetons
/// lesquels existent.
enum InvitationRefusal {
  unknownOrOtherAccount,
  expired,
  alreadyUsed,
  otherOrganization,
  unavailable,
}

/// L'invitation n'a pas ete acceptee. Rien n'a change cote serveur.
class InvitationNotAccepted implements Exception {
  const InvitationNotAccepted(this.reason);

  final InvitationRefusal reason;

  @override
  String toString() => 'InvitationNotAccepted(${reason.name})';
}
