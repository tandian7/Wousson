import 'package:supabase_flutter/supabase_flutter.dart' as supabase;

/// Les causes de mortalite proposees a la saisie.
///
/// LECTURE SEULE. Ces lignes ne naissent pas dans l'application : chaque
/// organisation recoit son jeu a l'ouverture, et definir le vocabulaire
/// d'une ferme est un acte de responsable, qui passe par un ecran a
/// construire.
///
/// Elles vivaient autrefois en dur dans `MortalityScreen`. Les avoir en
/// base permet a une ferme d'ajouter « Vol » ou de retirer « Predateur »
/// sans recompiler quoi que ce soit.
class MortalityCausesRepository {
  const MortalityCausesRepository(this._client);

  final supabase.SupabaseClient _client;

  /// Causes actives de [organizationId], dans l'ordre d'affichage voulu.
  ///
  /// Le filtre n'est pas une protection : RLS reste ce qui isole.
  ///
  /// Les plus frequentes en premier : une liste alphabetique ferait
  /// chercher a chaque saisie.
  Future<List<String>> active(String organizationId) async {
    final rows = await _client
        .from('mortality_causes')
        .select('label')
        .eq('organization_id', organizationId)
        .eq('is_active', true)
        .order('position')
        .order('label');

    return rows.map((row) => row['label'] as String).toList(growable: false);
  }
}
