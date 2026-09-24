import '../permissions/roles.dart';
import 'demo_organization.dart';

/// Contexte de l'utilisateur courant, tel que le serveur le resout.
///
/// Reflet exact de `public.current_user_context()`. Le client ne recompose
/// plus rien : il lit. C'est ce qui garantit que ce que l'interface affiche
/// correspond a ce que RLS autorise, puisque la fonction SQL est calculee
/// avec les memes primitives que les politiques.
///
/// `docs/roles-access.md` : « QUI ? -> User. QUE PEUT-IL FAIRE ? -> Role.
/// SUR QUELLES DONNEES ? -> Scope. QUI GARANTIT LA SECURITE ? -> RLS. »
/// Cette classe porte les trois premieres reponses ; la quatrieme reste au
/// serveur, et rien de ce qui est ici ne l'influence.
class UserContext {
  const UserContext({
    required this.userId,
    required this.isPlatformAdmin,
    this.email,
    this.fullName,
    this.organizationId,
    this.organizationName,
    this.organizationCurrency,
    this.receivableDueDays = 30,
    this.role,
    this.duties = const <MemberDuty>{},
    this.status,
    this.memberSince,
    this.farmIds = const <String>{},
    this.legalPending = false,
    this.canCreateOrganization = false,
    this.isDemo = false,
  });

  /// Aucune session. Etat initial et etat apres deconnexion.
  const UserContext.signedOut()
    : userId = null,
      email = null,
      fullName = null,
      isPlatformAdmin = false,
      organizationId = null,
      organizationName = null,
      organizationCurrency = null,
      receivableDueDays = 30,
      role = null,
      duties = const <MemberDuty>{},
      status = null,
      memberSince = null,
      farmIds = const <String>{},
      legalPending = false,
      canCreateOrganization = false,
      isDemo = false;

  /// La visite de la demonstration (ADR-025) : le compte du visiteur, dans
  /// l'organisation de demo, avec le role du responsable. Ses permissions
  /// se reduisent a la lecture dans `AccessControl`.
  factory UserContext.demo(UserContext visitor, DemoOrganization demo) =>
      UserContext(
        userId: visitor.userId,
        email: visitor.email,
        fullName: visitor.fullName,
        isPlatformAdmin: false,
        organizationId: demo.id,
        organizationName: demo.name,
        organizationCurrency: demo.currency,
        role: OrgRole.farmManager,
        status: MemberStatus.active,
        farmIds: demo.farmIds,
        // Une nouvelle version des conditions s'accepte avant de visiter.
        legalPending: visitor.legalPending,
        isDemo: true,
      );

  /// Lit la reponse de `public.current_user_context()`.
  ///
  /// Les valeurs inconnues donnent `null` plutot qu'une valeur devinee :
  /// un role qu'on ne sait pas lire ne doit pas se transformer en acces.
  factory UserContext.fromJson(Map<String, Object?> json) {
    if (json['authenticated'] != true) return const UserContext.signedOut();

    final farms = json['farm_ids'];
    return UserContext(
      userId: json['user_id'] as String?,
      email: json['email'] as String?,
      fullName: json['full_name'] as String?,
      isPlatformAdmin: json['is_platform_admin'] == true,
      organizationId: json['organization_id'] as String?,
      organizationName: json['organization_name'] as String?,
      organizationCurrency: json['organization_currency'] as String?,
      receivableDueDays: (json['receivable_due_days'] as num?)?.toInt() ?? 30,
      role: OrgRole.tryParse(json['role'] as String?),
      duties: MemberDuty.parseAll(json['duties']),
      status: MemberStatus.tryParse(json['status'] as String?),
      memberSince: DateTime.tryParse(json['member_since'] as String? ?? ''),
      farmIds: farms is List
          ? <String>{for (final id in farms) id.toString()}
          : const <String>{},
      legalPending: json['legal_pending'] == true,
      canCreateOrganization: json['can_create_organization'] == true,
    );
  }

  final String? userId;
  final String? email;
  final String? fullName;

  /// Appartenance a l'equipe Wousson.
  ///
  /// Ce n'est pas un role d'organisation : le type [OrgRole] ne le contient
  /// pas. Voir `docs/architecture/ADR-004-acces-support-plateforme.md`.
  final bool isPlatformAdmin;

  final String? organizationId;
  final String? organizationName;
  final String? organizationCurrency;

  /// Au bout de combien de jours un impaye est signale en retard.
  ///
  /// UNE VENTE N'A PAS DE DATE D'ECHEANCE, et il n'en faut pas : sur un
  /// marche de Conakry, une alveole se vend sans terme ecrit. Le delai est
  /// une pratique d'exploitation, donc un reglage.
  final int receivableDueDays;

  final OrgRole? role;

  /// Blocs de gestes attribues par le responsable (ADR-027).
  final Set<MemberDuty> duties;

  final MemberStatus? status;
  final DateTime? memberSince;

  /// Fermes accessibles, telles que resolues par le serveur.
  final Set<String> farmIds;

  /// Une version des conditions d'utilisation reste a accepter (ADR-023).
  final bool legalPending;

  /// Compte sans aucune appartenance, quel qu'en soit le statut : il peut
  /// creer son organisation. Un membre suspendu, lui, ne le peut pas.
  final bool canCreateOrganization;

  /// Visite de la demonstration, et non appartenance reelle.
  final bool isDemo;

  // --- Les trois etats possibles ----------------------------------------
  //
  // Les distinguer est indispensable : « vous n'appartenez a aucune
  // organisation » et « votre organisation n'a aucun membre » demandent des
  // reponses opposees a l'utilisateur.

  /// Aucune session.
  bool get isSignedOut => userId == null;

  /// Session valide, mais aucune appartenance active.
  ///
  /// Trois situations mènent ici : un membre de l'equipe plateforme, un
  /// compte suspendu ou desactive, un compte jamais rattache. Le serveur
  /// les traite identiquement, et c'est voulu : aucun n'a d'acces metier.
  bool get hasNoOrganization => !isSignedOut && organizationId == null;

  /// Membre actif d'une organisation.
  bool get isOrganizationMember =>
      organizationId != null && role != null && (status?.grantsAccess ?? false);

  @override
  String toString() =>
      'UserContext(org: $organizationId, role: ${role?.wireName}, '
      'platform: $isPlatformAdmin, farms: ${farmIds.length})';
}
