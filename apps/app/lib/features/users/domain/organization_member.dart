import '../../../core/i18n/l10n.dart';
import '../../../core/permissions/roles.dart';

/// Un membre d'une organisation, avec son profil.
///
/// `docs/roles-access.md` : « Ne pas supprimer un utilisateur qui quitte une
/// organisation : son historique doit rester identifiable. » Un membre
/// desactive figure donc dans cette liste, avec son statut.
class OrganizationMember {
  const OrganizationMember({
    required this.userId,
    required this.role,
    required this.status,
    required this.joinedAt,
    this.duties = const <MemberDuty>{},
    this.fullName,
    this.email,
  });

  factory OrganizationMember.fromRow(Map<String, Object?> row) {
    // La jointure PostgREST imbrique le profil sous la cle de la relation.
    final profile = row['profiles'];
    final fields = profile is Map<String, Object?> ? profile : null;

    return OrganizationMember(
      userId: row['user_id']! as String,
      role: OrgRole.tryParse(row['role'] as String?),
      status: MemberStatus.tryParse(row['status'] as String?),
      duties: MemberDuty.parseAll(row['duties']),
      joinedAt:
          DateTime.tryParse(row['created_at'] as String? ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0),
      fullName: fields?['full_name'] as String?,
      email: fields?['email'] as String?,
    );
  }

  final String userId;

  /// `null` si l'API renvoie un role inconnu de cette version du client.
  /// On affiche alors la valeur brute plutot que de deviner.
  final OrgRole? role;

  final MemberStatus? status;

  /// Blocs de gestes attribues par le responsable (ADR-027).
  final Set<MemberDuty> duties;

  final DateTime joinedAt;
  final String? fullName;
  final String? email;

  /// Nom affichable, avec repli sur l'adresse puis sur un libelle neutre.
  String displayNameIn(AppLocalizations l) {
    final name = fullName?.trim();
    if (name != null && name.isNotEmpty) return name;
    final address = email?.trim();
    if (address != null && address.isNotEmpty) return address;
    return l.usrNoName;
  }

  /// Le membre a-t-il acces aux donnees ?
  bool get isActive => status?.grantsAccess ?? false;
}
