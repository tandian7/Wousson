import '../../../core/permissions/roles.dart';

/// Libelles metier partages par les ecrans de gestion de l'equipe.
///
/// Les valeurs restent centralisees ici : l'API manipule les noms stables
/// `farm_manager` et `farm_operator`, jamais des phrases traduites pour
/// l'interface.
String roleLabel(OrgRole? role) => switch (role) {
  OrgRole.farmManager => 'Responsable',
  OrgRole.farmOperator => 'Gestionnaire',
  null => 'Rôle inconnu',
};

String statusLabel(MemberStatus? status) => switch (status) {
  MemberStatus.active => 'Actif',
  MemberStatus.invited => 'Invite',
  MemberStatus.suspended => 'Suspendu',
  MemberStatus.disabled => 'Désactivé',
  null => 'Statut inconnu',
};
