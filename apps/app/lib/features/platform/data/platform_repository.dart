import 'package:supabase_flutter/supabase_flutter.dart' as supabase;

import '../../../core/permissions/roles.dart';
import '../domain/platform_organization.dart';

/// Acces a la console plateforme.
///
/// Toutes les operations passent par des fonctions PostgreSQL qui
/// revalident l'appartenance a l'equipe. Un client qui appellerait ces
/// memes fonctions recevrait `42501`, meme si l'interface les lui avait
/// laissees visibles.
abstract interface class PlatformRepository {
  Future<List<PlatformOrganization>> organizations();

  /// Ouvre un client : organisation, premiere ferme, invitation du
  /// responsable. Les trois ensemble ou rien.
  Future<ProvisionedOrganization> provisionOrganization({
    required String name,
    required String managerEmail,
    String? farmName,
  });

  Future<void> createFarm({
    required String organizationId,
    required String name,
  });

  /// Invite un membre dans une organisation designee.
  Future<String> inviteToOrganization({
    required String organizationId,
    required String email,
    required OrgRole role,
  });
}

class SupabasePlatformRepository implements PlatformRepository {
  const SupabasePlatformRepository(this._client);

  final supabase.SupabaseClient _client;

  @override
  Future<List<PlatformOrganization>> organizations() async {
    final response = await _client.rpc<List<Object?>?>(
      'platform_organizations',
    );
    if (response == null) return const <PlatformOrganization>[];

    return response
        .map(
          (entry) =>
              PlatformOrganization.fromJson(entry! as Map<String, Object?>),
        )
        .toList();
  }

  @override
  Future<ProvisionedOrganization> provisionOrganization({
    required String name,
    required String managerEmail,
    String? farmName,
  }) async {
    final response = await _client.rpc<Map<String, Object?>>(
      'provision_organization',
      params: <String, Object?>{
        'p_name': name,
        'p_manager_email': managerEmail,
        'p_farm_name': farmName,
      },
    );

    final invitation = response['invitation']! as Map<String, Object?>;

    return ProvisionedOrganization(
      organizationId: response['organization_id']! as String,
      organizationName: response['organization_name']! as String,
      managerEmail: invitation['email']! as String,
      invitationToken: invitation['token']! as String,
      farmId: response['farm_id'] as String?,
    );
  }

  @override
  Future<void> createFarm({
    required String organizationId,
    required String name,
  }) async {
    // Insertion directe : la policy `farms_insert` autorise l'equipe
    // plateforme depuis la migration `platform_console`. Pas besoin d'une
    // fonction `security definer` la ou une policy suffit.
    await _client.from('farms').insert(<String, Object?>{
      'organization_id': organizationId,
      'name': name,
    });
  }

  @override
  Future<String> inviteToOrganization({
    required String organizationId,
    required String email,
    required OrgRole role,
  }) async {
    final response = await _client.rpc<Map<String, Object?>>(
      'create_invitation',
      params: <String, Object?>{
        'p_email': email,
        'p_role': role.wireName,
        'p_organization_id': organizationId,
      },
    );
    return response['token']! as String;
  }
}
