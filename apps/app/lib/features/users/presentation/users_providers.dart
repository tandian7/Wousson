import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../data/users_repository.dart';
import '../domain/invitation.dart';
import '../domain/organization_member.dart';

final usersRepositoryProvider = Provider<UsersRepository>((ref) {
  return SupabaseUsersRepository(ref.watch(supabaseClientProvider));
});

/// Membres de l'organisation courante.
///
/// Depend du contexte : un changement d'organisation ou de session recharge
/// la liste, sans qu'aucun ecran n'ait a s'en soucier.
final organizationMembersProvider = FutureProvider<List<OrganizationMember>>((
  ref,
) async {
  final context = await ref.watch(userContextProvider.future);
  if (!context.isOrganizationMember) return const <OrganizationMember>[];
  return ref.watch(usersRepositoryProvider).members();
});

/// Invitations de l'organisation courante.
///
/// RLS les reserve deja au responsable : un gestionnaire ou un agent
/// obtient une liste vide, sans que l'ecran ait a le verifier.
final organizationInvitationsProvider = FutureProvider<List<Invitation>>((
  ref,
) async {
  final context = await ref.watch(userContextProvider.future);
  if (!context.isOrganizationMember) return const <Invitation>[];
  return ref.watch(usersRepositoryProvider).invitations();
});

/// Fermes de chaque membre, indexees par utilisateur.
///
/// UN RESPONSABLE N'APPARAIT PAS FORCEMENT ICI, et ce n'est pas un oubli :
/// il voit toute son organisation sans rattachement explicite. Le
/// rattachement sert a BORNER -- un gestionnaire ou un agent ne voit que
/// les fermes ou il figure.
final farmAssignmentsProvider = FutureProvider<Map<String, Set<String>>>((
  ref,
) async {
  final context = await ref.watch(userContextProvider.future);
  if (!context.isOrganizationMember && !context.isPlatformAdmin) {
    return const <String, Set<String>>{};
  }
  return ref.watch(usersRepositoryProvider).farmAssignments();
});
