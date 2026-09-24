import 'package:supabase_flutter/supabase_flutter.dart' as supabase;

import '../domain/farm.dart';

/// Lecture des fermes accessibles.
///
/// Lit Supabase directement, comme tout le reste de l'application depuis
/// ADR-008.
///
/// `app.has_farm_access` filtre cote serveur : un responsable voit toutes
/// les fermes de son organisation, les autres roles uniquement celles ou
/// ils sont rattaches.
///
/// LE FILTRE `organization_id` N'EST PAS UNE PROTECTION. Tout compte lit
/// aussi la ferme de demonstration (ADR-025) : sans lui, elle se glisserait
/// dans la liste des fermes de chaque client.
class FarmsRepository {
  const FarmsRepository(this._client);

  final supabase.SupabaseClient _client;

  Future<List<Farm>> accessibleFarms(String organizationId) async {
    final rows = await _client
        .from('farms')
        .select('id, name, location, is_active')
        .eq('organization_id', organizationId)
        .eq('is_active', true)
        .order('name');

    return rows.map(Farm.fromRow).toList(growable: false);
  }
}
