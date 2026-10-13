import 'package:supabase_flutter/supabase_flutter.dart' as supabase;

import '../domain/home_layout.dart';

/// La disposition de l'accueil, dans le compte (ADR-035).
///
/// La lecture passe par RLS, qui ne rend que la ligne de l'appelant.
/// L'ecriture passe par `set_home_layout`, qui choisit l'organisation
/// active et refuse une carte inconnue.
class HomeLayoutRepository {
  const HomeLayoutRepository(this._client);

  final supabase.SupabaseClient _client;

  /// La disposition enregistree pour [organizationId], ou celle par defaut.
  Future<HomeLayout> load(String organizationId) async {
    final row = await _client
        .from('home_layouts')
        .select('card_order, hidden_cards')
        .eq('organization_id', organizationId)
        .maybeSingle();
    return row == null ? HomeLayout.standard : HomeLayout.fromRow(row);
  }

  Future<void> save(HomeLayout layout) => _client.rpc<void>(
    'set_home_layout',
    params: <String, Object?>{
      'p_order': <String>[for (final card in layout.order) card.wireName],
      'p_hidden': <String>[for (final card in layout.hidden) card.wireName],
    },
  );
}
