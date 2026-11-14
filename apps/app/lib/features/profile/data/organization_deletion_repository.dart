import 'package:supabase_flutter/supabase_flutter.dart' as supabase;

import '../../../core/errors/server_messages.dart';
import '../../../core/errors/user_message.dart';
import '../../../core/i18n/l10n.dart';
import '../domain/deletion_request.dart';

/// Demander, lire et annuler la suppression de l'organisation (ADR-026).
///
/// LA DEMANDE PASSE PAR UNE FONCTION EDGE, qui verifie le mot de passe sans
/// toucher a la session de l'appareil. L'annulation et la lecture sont des
/// appels directs : ni l'une ni l'autre ne detruit quoi que ce soit.
class OrganizationDeletionRepository {
  const OrganizationDeletionRepository(this._client);

  final supabase.SupabaseClient _client;

  Future<DeletionRequest> status() async {
    final row =
        await _client.rpc<dynamic>('organization_deletion_status')
            as Map<String, dynamic>;
    return DeletionRequest.fromJson(row);
  }

  Future<DeletionRequestResult> request(String password) async {
    try {
      final response = await _client.functions.invoke(
        'request-organization-deletion',
        body: <String, String>{'password': password},
      );
      final data = response.data;
      if (response.status == 200 && data is Map) {
        return DeletionRequested(
          DeletionRequest.fromJson(Map<String, Object?>.from(data)),
        );
      }
      return _refused(data);
    } on supabase.FunctionException catch (error) {
      return _refused(error.details);
    } on Object catch (error) {
      return DeletionRequestUnavailable(
        describeFailure(
          error,
          action: currentL10n.delRequestFailedAction,
        ).message,
      );
    }
  }

  Future<DeletionRequest> cancel() async {
    final row =
        await _client.rpc<dynamic>('cancel_organization_deletion')
            as Map<String, dynamic>;
    return DeletionRequest.fromJson(row);
  }

  DeletionRequestResult _refused(Object? data) {
    final code = data is Map ? data['code'] as String? : null;
    final message = data is Map ? data['error'] as String? : null;

    return switch (code) {
      'invalid_password' => const DeletionPasswordRefused(),
      'rate_limited' => DeletionRequestUnavailable(
        currentL10n.authTooManyAttempts,
      ),
      'unauthenticated' => DeletionRequestUnavailable(
        currentL10n.authSessionExpired,
      ),
      _ => DeletionRequestUnavailable(
        message == null
            ? currentL10n.delRequestFailedAction
            : translateServerMessage(message, currentL10n),
      ),
    };
  }
}
