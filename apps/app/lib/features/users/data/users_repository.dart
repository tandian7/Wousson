import 'package:supabase_flutter/supabase_flutter.dart' as supabase;

import '../../../core/permissions/roles.dart';
import '../domain/invitation.dart';
import '../domain/organization_member.dart';

/// Acces aux membres et aux invitations de l'organisation courante.
///
/// AUCUN filtre `organization_id` n'est pose ici, et c'est deliberé. Les
/// politiques RLS filtrent deja : ajouter un filtre client laisserait croire
/// que c'est lui qui protege, et masquerait une eventuelle faille de policy
/// au lieu de la reveler.
///
/// Voir `docs/architecture/ADR-002-multi-tenancy-rls.md`.
abstract interface class UsersRepository {
  Future<List<OrganizationMember>> members();

  Future<List<Invitation>> invitations();

  Future<IssuedInvitation> invite({
    required String email,
    required OrgRole role,
    String? farmId,
  });

  Future<void> revokeInvitation(String invitationId);

  /// Change le role d'un membre.
  ///
  /// DEUX GARDE-FOUS COTE SERVEUR, et aucun des deux n'est negociable :
  /// `app.guard_member_self_demotion` empeche de reduire son propre acces,
  /// et `app.guard_last_active_manager` empeche de retirer le dernier
  /// responsable actif. Une organisation sans responsable serait
  /// definitivement bloquee -- personne ne pourrait plus inviter.
  Future<void> changeRole({required String userId, required OrgRole role});

  /// Desactive ou reactive un membre.
  ///
  /// ON NE SUPPRIME PAS UN MEMBRE. Ses saisies portent son identite : le
  /// retirer laisserait des collectes et des depenses sans auteur. On le
  /// desactive, il perd tout acces, et l'historique reste lisible.
  Future<void> changeStatus({
    required String userId,
    required MemberStatus status,
  });

  /// Fermes auxquelles chaque membre est rattache, indexees par
  /// utilisateur.
  Future<Map<String, Set<String>>> farmAssignments();

  /// Rattache un membre a une ferme.
  Future<void> attachToFarm({
    required String organizationId,
    required String farmId,
    required String userId,
  });

  /// Retire un membre d'une ferme.
  Future<void> detachFromFarm({required String farmId, required String userId});
}

class SupabaseUsersRepository implements UsersRepository {
  const SupabaseUsersRepository(this._client);

  final supabase.SupabaseClient _client;

  /// Nom de l'Edge Function qui cree l'invitation puis tente l'envoi.
  static const String _inviteFunction = 'send-invitation';

  @override
  Future<List<OrganizationMember>> members() async {
    final rows = await _client
        .from('organization_members')
        .select('user_id, role, status, created_at, profiles(full_name, email)')
        .order('created_at');

    return rows.map(OrganizationMember.fromRow).toList();
  }

  @override
  Future<List<Invitation>> invitations() async {
    final rows = await _client
        .from('invitations')
        .select(
          'id, email, role, status, created_at, expires_at, farm_id, '
          'invited_by:profiles!invitations_created_by_fkey(full_name)',
        )
        .order('created_at', ascending: false);

    return rows.map(Invitation.fromRow).toList();
  }

  @override
  Future<IssuedInvitation> invite({
    required String email,
    required OrgRole role,
    String? farmId,
  }) async {
    // L'Edge Function cree l'invitation avec le JWT de l'appelant, puis
    // tente l'envoi avec la cle serveur. L'autorisation reste donc celle de
    // l'utilisateur, jamais celle de la fonction.
    final response = await _client.functions.invoke(
      _inviteFunction,
      body: <String, Object?>{
        'email': email,
        'role': role.wireName,
        'farm_id': ?farmId,
      },
    );

    final data = response.data;
    if (data is! Map) {
      throw StateError("reponse inattendue du service d'invitation");
    }

    final payload = Map<String, Object?>.from(data);
    if (payload['error'] != null) {
      throw InvitationFailure(payload['error'].toString());
    }

    return IssuedInvitation(
      invitationId: payload['invitation_id']! as String,
      email: payload['email']! as String,
      token: payload['token']! as String,
      expiresAt:
          DateTime.tryParse(payload['expires_at'] as String? ?? '') ??
          DateTime.now().toUtc().add(const Duration(days: 7)),
      deliveredByEmail: payload['delivered_by_email'] == true,
      acceptUrl: payload['accept_url'] as String?,
    );
  }

  @override
  Future<void> revokeInvitation(String invitationId) async {
    // Revocation par simple mise a jour : la policy `invitations_update`
    // n'autorise que `revoked` et `expired`. Passer a `accepted` echouerait,
    // ce qui est le comportement voulu.
    await _client
        .from('invitations')
        .update(<String, Object?>{'status': 'revoked'})
        .eq('id', invitationId);
  }

  @override
  Future<void> changeRole({
    required String userId,
    required OrgRole role,
  }) async {
    await _client
        .from('organization_members')
        .update(<String, Object?>{'role': role.wireName})
        .eq('user_id', userId);
  }

  @override
  Future<void> changeStatus({
    required String userId,
    required MemberStatus status,
  }) async {
    await _client
        .from('organization_members')
        .update(<String, Object?>{'status': status.wireName})
        .eq('user_id', userId);
  }

  @override
  Future<Map<String, Set<String>>> farmAssignments() async {
    final rows = await _client.from('farm_members').select('user_id, farm_id');

    final byUser = <String, Set<String>>{};
    for (final row in rows) {
      final userId = row['user_id'] as String;
      (byUser[userId] ??= <String>{}).add(row['farm_id'] as String);
    }
    return byUser;
  }

  @override
  Future<void> attachToFarm({
    required String organizationId,
    required String farmId,
    required String userId,
  }) async {
    await _client.from('farm_members').insert(<String, Object?>{
      'organization_id': organizationId,
      'farm_id': farmId,
      'user_id': userId,
    });
  }

  @override
  Future<void> detachFromFarm({
    required String farmId,
    required String userId,
  }) async {
    await _client
        .from('farm_members')
        .delete()
        .eq('farm_id', farmId)
        .eq('user_id', userId);
  }
}

/// Echec metier d'une invitation, formule pour l'utilisateur.
class InvitationFailure implements Exception {
  const InvitationFailure(this.message);

  final String message;

  @override
  String toString() => message;
}
