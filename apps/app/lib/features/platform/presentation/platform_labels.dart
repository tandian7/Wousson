import '../../../core/i18n/l10n.dart';

/// « 2 fermes, 1 membre ». La meme phrase sur la liste des clients et sur
/// leur fiche.
String farmsAndMembers(int farms, int members, AppLocalizations l) =>
    l.platFarmsAndMembers(
      farms > 1 ? l.platFarmsMany(farms) : l.platFarmOne,
      members > 1 ? l.teamMembersMany(members) : l.teamMemberOne,
    );
