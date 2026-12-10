import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as supabase;

import '../../../app/providers.dart';
import '../../../core/errors/user_message.dart';
import '../../../core/i18n/l10n.dart';
import '../domain/support_conversation.dart';

/// La fenêtre de 24 heures de Meta est fermée : seul un modèle approuvé
/// pourrait encore partir, et l'équipe répond par courriel.
class SupportReplyWindowClosed implements Exception {
  const SupportReplyWindowClosed();
}

/// La réponse n'est pas partie. [message] est destiné à l'écran.
class SupportReplyFailure implements Exception {
  const SupportReplyFailure(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Le support WhatsApp de l'équipe Wousson (ADR-055).
///
/// Lecture sous RLS : seul l'administrateur plateforme lit ces lignes. La
/// réponse passe par la fonction Edge, qui détient le numéro complet.
abstract interface class WhatsappSupportRepository {
  /// « À traiter » d'abord, puis le dernier message reçu le plus récent.
  Future<List<SupportConversation>> conversations();

  /// Les échanges d'une conversation, du plus ancien au plus récent.
  Future<List<SupportMessage>> messages(String conversationId);

  Future<void> close(String conversationId);

  /// Lève [SupportReplyWindowClosed] si Meta refuserait le message, et
  /// [SupportReplyFailure] pour tout autre échec.
  Future<void> reply(String conversationId, String body);
}

class SupabaseWhatsappSupportRepository implements WhatsappSupportRepository {
  const SupabaseWhatsappSupportRepository(this._client);

  static const String _replyFunction = 'whatsapp-support-reply';

  final supabase.SupabaseClient _client;

  @override
  Future<List<SupportConversation>> conversations() async {
    final rows = await _client.from('support_conversation_list').select();
    return sortForDesk(rows.map(SupportConversation.fromJson));
  }

  @override
  Future<List<SupportMessage>> messages(String conversationId) async {
    final rows = await _client
        .from('support_messages')
        .select(
          'id, conversation_id, direction, body, source, matched_topic, '
          'created_at',
        )
        .eq('conversation_id', conversationId)
        .order('created_at', ascending: true);
    return rows.map(SupportMessage.fromJson).toList();
  }

  @override
  Future<void> close(String conversationId) async {
    await _client.rpc<void>(
      'close_support_conversation',
      params: <String, Object?>{'p_id': conversationId},
    );
  }

  @override
  Future<void> reply(String conversationId, String body) async {
    final l10n = currentL10n;
    try {
      await _client.functions.invoke(
        _replyFunction,
        body: <String, Object?>{
          'conversation_id': conversationId,
          'body': body,
        },
      );
    } on supabase.FunctionException catch (error) {
      final details = error.details;
      final code = details is Map ? details['code'] : null;
      if (error.status == 409 && code == 'window_closed') {
        throw const SupportReplyWindowClosed();
      }
      throw SupportReplyFailure(switch (error.status) {
        403 => l10n.waDeskReplyForbidden,
        502 => l10n.waDeskReplySendFailed,
        _ => l10n.waDeskReplyFailed,
      });
    } on Object catch (error) {
      throw SupportReplyFailure(
        describeFailure(error, action: l10n.waDeskReplyFailed).message,
      );
    }
  }
}

final whatsappSupportRepositoryProvider = Provider<WhatsappSupportRepository>(
  (ref) => SupabaseWhatsappSupportRepository(ref.watch(supabaseClientProvider)),
);
