import 'package:supabase_flutter/supabase_flutter.dart' as supabase;

import '../../../core/identity/demo_organization.dart';

/// L'organisation de demonstration (ADR-025).
///
/// Tout compte authentifie la lit, par une policy de lecture seule. Elle
/// n'est jamais ecrite d'ici : une tache de nuit la tient a jour.
class DemoRepository {
  const DemoRepository(this._client);

  final supabase.SupabaseClient _client;

  /// `null` si le projet n'a pas de demonstration.
  Future<DemoOrganization?> find() async {
    final org = await _client
        .from('organizations')
        .select('id, name, default_currency')
        .eq('is_demo', true)
        .maybeSingle();
    if (org == null) return null;

    final farms = await _client
        .from('farms')
        .select('id')
        .eq('organization_id', org['id'] as String)
        .eq('is_active', true);

    return DemoOrganization(
      id: org['id'] as String,
      name: org['name'] as String,
      currency: org['default_currency'] as String,
      farmIds: <String>{for (final f in farms) f['id'] as String},
    );
  }
}
