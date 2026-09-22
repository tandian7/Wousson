import '../../../core/i18n/l10n.dart';
import '../../../core/permissions/roles.dart';
import '../../users/domain/invitation.dart';

/// Une organisation cliente, vue depuis la console plateforme.
///
/// Ne porte AUCUNE donnee d'exploitation : ni collecte, ni cheptel, ni
/// finance. Uniquement la structure et les personnes, ce dont l'equipe
/// Wousson a besoin pour ouvrir et suivre un compte.
/// Voir `docs/architecture/ADR-004-acces-support-plateforme.md`.
class PlatformOrganization {
  const PlatformOrganization({
    required this.id,
    required this.name,
    required this.slug,
    required this.farms,
    required this.members,
    required this.pendingInvitations,
    this.createdAt,
    this.legalName,
    this.legalForm,
    this.taxId,
    this.tradeRegister,
    this.taxRegime,
    this.address,
    this.phone,
    this.contactEmail,
  });

  factory PlatformOrganization.fromJson(Map<String, Object?> json) {
    final farms = json['farms'];
    final members = json['members'];

    return PlatformOrganization(
      id: json['id']! as String,
      name: json['name']! as String,
      slug: json['slug'] as String? ?? '',
      createdAt: DateTime.tryParse(json['created_at'] as String? ?? ''),
      farms: farms is List
          ? farms
                .map((f) => PlatformFarm.fromJson(f as Map<String, Object?>))
                .toList()
          : const <PlatformFarm>[],
      members: members is List
          ? members
                .map((m) => PlatformMember.fromJson(m as Map<String, Object?>))
                .toList()
          : const <PlatformMember>[],
      pendingInvitations: (json['pending_invitations'] as num?)?.toInt() ?? 0,
      legalName: _text(json['legal_name']),
      legalForm: _text(json['legal_form']),
      taxId: _text(json['tax_id']),
      tradeRegister: _text(json['trade_register']),
      taxRegime: _text(json['tax_regime']),
      address: _text(json['address']),
      phone: _text(json['phone']),
      contactEmail: _text(json['contact_email']),
    );
  }

  final String id;
  final String name;
  final String slug;
  final DateTime? createdAt;
  final List<PlatformFarm> farms;
  final List<PlatformMember> members;
  final int pendingInvitations;

  /// Identite legale. Elle ne sert pas a l'application : elle sert aux
  /// pieces que le client emet, facture, recu, bon d'entree et de sortie.
  final String? legalName;
  final String? legalForm;
  final String? taxId;
  final String? tradeRegister;
  final String? taxRegime;
  final String? address;
  final String? phone;
  final String? contactEmail;

  /// Ce qui manque pour que ce client puisse emettre une piece opposable.
  ///
  /// MEME LISTE QUE `LegalIdentity.missing`, et ce n'est pas un hasard : la
  /// console doit voir exactement ce que le client verra refuser.
  List<String> missingLegalMentionsIn(AppLocalizations l) => <String>[
    if (legalName == null) l.docMissingLegalName,
    if (taxId == null) l.docMissingTaxId,
    if (tradeRegister == null) l.docMissingTradeRegister,
    if (address == null) l.docMissingAddress,
  ];

  bool get canIssueDocuments =>
      legalName != null &&
      taxId != null &&
      tradeRegister != null &&
      address != null;

  /// Le ou les responsables de l'organisation.
  List<PlatformMember> get managers =>
      members.where((m) => m.role == OrgRole.farmManager).toList();

  /// Une organisation sans responsable actif est inexploitable : personne
  /// ne peut y inviter qui que ce soit. C'est la situation a corriger en
  /// priorite, et la console doit la signaler.
  bool get hasActiveManager =>
      managers.any((m) => m.status == MemberStatus.active);

  static String? _text(Object? value) {
    if (value is! String) return null;
    final trimmed = value.trim();
    return trimmed.isEmpty ? null : trimmed;
  }
}

class PlatformFarm {
  const PlatformFarm({
    required this.id,
    required this.name,
    required this.isActive,
  });

  factory PlatformFarm.fromJson(Map<String, Object?> json) => PlatformFarm(
    id: json['id']! as String,
    name: json['name']! as String,
    isActive: json['is_active'] != false,
  );

  final String id;
  final String name;
  final bool isActive;
}

class PlatformMember {
  const PlatformMember({
    required this.userId,
    required this.role,
    required this.status,
    this.email,
    this.fullName,
    this.joinedAt,
  });

  factory PlatformMember.fromJson(Map<String, Object?> json) => PlatformMember(
    userId: json['user_id']! as String,
    role: OrgRole.tryParse(json['role'] as String?),
    status: MemberStatus.tryParse(json['status'] as String?),
    email: json['email'] as String?,
    fullName: json['full_name'] as String?,
    joinedAt: DateTime.tryParse(json['joined_at'] as String? ?? ''),
  );

  final String userId;
  final OrgRole? role;
  final MemberStatus? status;
  final String? email;
  final String? fullName;
  final DateTime? joinedAt;

  String displayNameIn(AppLocalizations l) {
    final name = fullName?.trim();
    if (name != null && name.isNotEmpty) return name;
    return email?.trim().isNotEmpty ?? false ? email! : l.platNoNameAccount;
  }
}

/// Resultat de l'ouverture d'un client.
class ProvisionedOrganization {
  const ProvisionedOrganization({
    required this.organizationId,
    required this.organizationName,
    required this.managerEmail,
    this.invitationToken,
    this.farmId,
    this.acceptUrl,
    this.deliveredByEmail = false,
    this.deliveryProblem,
    this.deliveryNote,
  });

  final String organizationId;
  final String organizationName;
  final String managerEmail;

  /// Jeton en clair, ou `null`.
  ///
  /// NUL QUAND LE COURRIEL EST PARTI. Voir `IssuedInvitation.token` : le
  /// declarer obligatoire faisait echouer la lecture de la reponse sur le
  /// chemin nominal, et le repli ouvrait alors une SECONDE organisation.
  final String? invitationToken;

  final String? farmId;

  /// Lien d'acceptation. N'est montre qu'en cas d'echec d'envoi.
  final String? acceptUrl;

  /// Vrai quand le courriel est parti.
  final bool deliveredByEmail;

  /// Pourquoi l'envoi a manque, quand il a manque.
  final InvitationError? deliveryProblem;

  /// Ce que le serveur de courriel a repondu, mot pour mot.
  final String? deliveryNote;
}
