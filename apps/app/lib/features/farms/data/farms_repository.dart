import 'package:supabase_flutter/supabase_flutter.dart' as supabase;

import '../domain/farm.dart';

/// Lecture des fermes accessibles.
///
/// Lit Supabase directement, comme tout le reste de l'application depuis
/// ADR-008.
///
/// AUCUN filtre `organization_id` ni `farm_id` ici. `app.has_farm_access`
/// filtre deja cote serveur : un responsable voit toutes les fermes de son
/// organisation, les autres roles uniquement celles ou ils sont rattaches.
/// Poser un filtre client laisserait croire que c'est lui qui protege.
class FarmsRepository {
  const FarmsRepository(this._client);

  final supabase.SupabaseClient _client;

  Future<List<Farm>> accessibleFarms() async {
    final rows = await _client
        .from('farms')
        .select('id, name, location, is_active')
        .eq('is_active', true)
        .order('name');

    return rows.map(Farm.fromRow).toList(growable: false);
  }
}
