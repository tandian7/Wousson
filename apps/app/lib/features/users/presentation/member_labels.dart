import '../../../core/i18n/l10n.dart';
import '../../../core/permissions/roles.dart';

/// Libelles metier partages par les ecrans de gestion de l'equipe.
///
/// Les valeurs restent centralisees ici : l'API manipule les noms stables
/// `farm_manager` et `farm_operator`, jamais des phrases traduites pour
/// l'interface.
String roleLabel(OrgRole? role, AppLocalizations l) => switch (role) {
  OrgRole.farmManager => l.usrRoleSupervisor,
  OrgRole.farmOperator => l.usrRoleFarmManager,
  null => l.usrRoleUnknown,
};

String statusLabel(MemberStatus? status, AppLocalizations l) =>
    switch (status) {
      MemberStatus.active => l.usrStatusActive,
      MemberStatus.invited => l.usrStatusInvited,
      MemberStatus.suspended => l.usrStatusSuspended,
      MemberStatus.disabled => l.usrStatusDisabled,
      null => l.usrStatusUnknown,
    };
