import 'package:supabase_flutter/supabase_flutter.dart' as supabase;

/// La liaison d'un numéro WhatsApp au compte (ADR-052).
///
/// Relier ne se fait pas d'ici : l'application demande un code, et c'est le
/// membre qui le renvoie par WhatsApp. Le webhook relie alors le numéro
/// qui a écrit.
class WhatsappLinkRepository {
  const WhatsappLinkRepository(this._client);

  final supabase.SupabaseClient _client;

  /// Le numéro relié au membre connecté, ou `null`.
  Future<String?> myPhone(String userId) async {
    final row = await _client
        .from('whatsapp_links')
        .select('phone')
        .eq('user_id', userId)
        .maybeSingle();
    return row?['phone'] as String?;
  }

  /// Un code de huit caractères, valable 15 minutes. Le précédent ne sert plus.
  Future<String> createCode() async {
    final rows = await _client.rpc<List<dynamic>>('create_whatsapp_link_code');
    return rows.cast<Map<String, dynamic>>().single['code'] as String;
  }

  Future<void> unlink(String userId) =>
      _client.from('whatsapp_links').delete().eq('user_id', userId);
}
