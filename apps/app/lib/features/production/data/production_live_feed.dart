import 'package:supabase_flutter/supabase_flutter.dart' as supabase;

/// Les changements de collecte et de cheptel d'une ferme, en direct
/// (ADR-030).
///
/// UN SIGNAL, PAS UNE DONNEE. Le contenu du message n'est pas transmis a
/// l'appelant : il relit le serveur, et il n'existe qu'une facon de
/// compter.
///
/// Insertions et modifications seulement. Realtime ne filtre pas un
/// effacement et ne lui applique pas RLS ; l'ecouter ferait recevoir ceux
/// des autres organisations.
class ProductionLiveFeed {
  const ProductionLiveFeed(this._client);

  final supabase.SupabaseClient _client;

  static const List<String> _tables = <String>[
    'egg_collections',
    'livestock_events',
  ];

  /// Ecoute [farmId]. [onChange] a chaque ecriture, [onStatus] a chaque
  /// ouverture (vrai) ou coupure (faux) du canal. Renvoie de quoi fermer.
  void Function() listen(
    String farmId, {
    required void Function() onChange,
    required void Function(bool connected) onStatus,
  }) {
    var channel = _client.channel('ponte:$farmId');

    for (final table in _tables) {
      for (final event in <supabase.PostgresChangeEvent>[
        supabase.PostgresChangeEvent.insert,
        supabase.PostgresChangeEvent.update,
      ]) {
        channel = channel.onPostgresChanges(
          event: event,
          schema: 'public',
          table: table,
          filter: supabase.PostgresChangeFilter(
            type: supabase.PostgresChangeFilterType.eq,
            column: 'farm_id',
            value: farmId,
          ),
          callback: (_) => onChange(),
        );
      }
    }

    channel.subscribe(
      (status, _) =>
          onStatus(status == supabase.RealtimeSubscribeStatus.subscribed),
    );

    return () => _client.removeChannel(channel);
  }
}
