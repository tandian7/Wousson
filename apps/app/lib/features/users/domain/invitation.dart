import '../../../core/permissions/roles.dart';

/// Etat d'une invitation.
///
/// Correspond aux valeurs autorisees par la contrainte de la table
/// `public.invitations`.
enum InvitationStatus {
  pending('pending', 'En attente'),
  accepted('accepted', 'Acceptee'),
  revoked('revoked', 'Revoquee'),
  expired('expired', 'Expiree');

  const InvitationStatus(this.wireName, this.label);

  final String wireName;
  final String label;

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
  String labelAt(DateTime now) =>
      isExpiredAt(now) ? InvitationStatus.expired.label : (status?.label ?? '');
}

/// Resultat de la creation d'une invitation.
///
/// Porte le jeton en clair, qui n'existe qu'ici et ne sera plus jamais
/// disponible. L'interface doit le presenter immediatement.
class IssuedInvitation {
  const IssuedInvitation({
    required this.invitationId,
    required this.email,
    required this.token,
    required this.expiresAt,
    this.deliveredByEmail = false,
    this.acceptUrl,
  });

  final String invitationId;
  final String email;

  /// Retourne une seule fois par le serveur. Ni relisible, ni stocke.
  final String token;

  final DateTime expiresAt;

  /// Le courriel est-il reellement parti ?
  ///
  /// Le SMTP par defaut de Supabase est fortement limite. Quand l'envoi
  /// echoue, le lien reste affiche pour transmission manuelle.
  final bool deliveredByEmail;

  final String? acceptUrl;
}
