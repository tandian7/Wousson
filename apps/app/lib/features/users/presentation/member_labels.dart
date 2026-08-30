import '../../../core/permissions/roles.dart';

/// Libelles metier partages par les ecrans de gestion de l'equipe.
///
/// Les valeurs restent centralisees ici : l'API manipule les noms stables
/// `farm_manager`, `farm_operator` et `field_agent`, jamais des phrases
/// traduites pour l'interface.
String roleLabel(OrgRole? role) => switch (role) {
  OrgRole.farmManager => 'Responsable',
  OrgRole.farmOperator => 'Gestionnaire',
  OrgRole.fieldAgent => 'Agent terrain',
  null => 'Role inconnu',
};

String statusLabel(MemberStatus? status) => switch (status) {
  MemberStatus.active => 'Actif',
  MemberStatus.invited => 'Invite',
  MemberStatus.suspended => 'Suspendu',
  MemberStatus.disabled => 'Desactive',
  null => 'Statut inconnu',
};
