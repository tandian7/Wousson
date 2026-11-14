import 'package:supabase_flutter/supabase_flutter.dart' as supabase;

import '../domain/app_notification.dart';

/// Acces aux alertes de l'utilisateur courant.
///
/// AUCUN FILTRE `user_id` N'EST POSE ICI. La policy `notifications_select_own`
/// s'en charge : ajouter un filtre client laisserait croire que c'est lui
/// qui protege, et masquerait une faille de policy au lieu de la reveler.
/// Voir `docs/architecture/ADR-002-multi-tenancy-rls.md`.
abstract interface class NotificationsRepository {
  /// Produit les alertes manquantes pour l'appelant. Retourne le nombre
  /// creees.
  ///
  /// APPELEE PAR LE CLIENT, faute d'ordonnanceur dans la pile. Elle est
  /// idempotente : deux appels de suite ne creent rien la seconde fois.
  Future<int> refresh();

  Future<List<AppNotification>> list();

  /// Marque lues les alertes designees, ou toutes si la liste est vide.
  Future<int> markRead({List<String> ids = const <String>[]});

  /// Supprime de la boîte les alertes désignées, lues ou non (ADR-041).
  Future<int> dismiss(List<String> ids);

  Future<List<NotificationPreference>> preferences();

  Future<void> setPreference({
    required NotificationKind kind,
    required NotificationChannel channel,
    required bool enabled,
  });
}

class SupabaseNotificationsRepository implements NotificationsRepository {
  const SupabaseNotificationsRepository(this._client);

  final supabase.SupabaseClient _client;

  @override
  Future<int> refresh() async {
    final result = await _client.rpc<dynamic>('refresh_notifications');
    return (result as num?)?.toInt() ?? 0;
  }

  @override
  Future<List<AppNotification>> list() async {
    final rows = await _client
        .from('notifications')
        .select('id, kind, title, body, occurred_on, created_at, read_at')
        // Les non lues d'abord, puis les plus recentes : c'est l'ordre dans
        // lequel on ouvre une liste d'alertes.
        .order('read_at', ascending: true, nullsFirst: true)
        .order('created_at', ascending: false)
        .limit(100);

    return rows
        .map(_readNotification)
        .whereType<AppNotification>()
        .toList(growable: false);
  }

  @override
  Future<int> markRead({List<String> ids = const <String>[]}) async {
    final result = await _client.rpc<dynamic>(
      'mark_notifications_read',
      params: <String, dynamic>{'p_ids': ids.isEmpty ? null : ids},
    );
    return (result as num?)?.toInt() ?? 0;
  }

  @override
  Future<int> dismiss(List<String> ids) async {
    final result = await _client.rpc<dynamic>(
      'dismiss_notifications',
      params: <String, dynamic>{'p_ids': ids},
    );
    return (result as num?)?.toInt() ?? 0;
  }

  @override
  Future<List<NotificationPreference>> preferences() async {
    final rows = await _client.rpc<dynamic>('my_notification_preferences');

    return (rows as List<dynamic>)
        .map((row) => _readPreference(row as Map<String, dynamic>))
        .whereType<NotificationPreference>()
        .toList(growable: false);
  }

  @override
  Future<void> setPreference({
    required NotificationKind kind,
    required NotificationChannel channel,
    required bool enabled,
  }) async {
    await _client.rpc<dynamic>(
      'set_notification_preference',
      params: <String, dynamic>{
        'p_kind': kind.wireName,
        'p_channel': channel.wireName,
        'p_enabled': enabled,
      },
    );
  }

  /// Une alerte d'un type inconnu est ignoree, jamais devinee.
  AppNotification? _readNotification(Map<String, dynamic> row) {
    final kind = NotificationKind.tryParse(row['kind'] as String?);
    if (kind == null) return null;

    return AppNotification(
      id: row['id'] as String,
      kind: kind,
      title: row['title'] as String,
      body: row['body'] as String,
      occurredOn: DateTime.parse(row['occurred_on'] as String),
      createdAt: DateTime.parse(row['created_at'] as String),
      readAt: row['read_at'] == null
          ? null
          : DateTime.parse(row['read_at'] as String),
    );
  }

  NotificationPreference? _readPreference(Map<String, dynamic> row) {
    final kind = NotificationKind.tryParse(row['kind'] as String?);
    final channel = NotificationChannel.tryParse(row['channel'] as String?);
    if (kind == null || channel == null) return null;

    return NotificationPreference(
      kind: kind,
      channel: channel,
      enabled: row['enabled'] as bool? ?? false,
      concerned: row['concerned'] as bool? ?? false,
    );
  }
}
