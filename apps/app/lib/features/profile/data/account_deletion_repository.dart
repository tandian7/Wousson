import 'package:supabase_flutter/supabase_flutter.dart' as supabase;

import '../../../core/errors/server_messages.dart';
import '../../../core/errors/user_message.dart';
import '../../../core/i18n/l10n.dart';
import '../domain/deletion_request.dart';

/// Fermer son propre compte (ADR-039).
///
/// TOUT SE PASSE DANS LA FONCTION EDGE : la preuve du mot de passe, le
/// retrait de l'appartenance, la destruction de l'adresse et des sessions.
/// Le client n'a aucun autre chemin, et c'est voulu.
class AccountDeletionRepository {
  const AccountDeletionRepository(this._client);

  final supabase.SupabaseClient _client;

  Future<AccountDeletionResult> deleteOwnAccount(String password) async {
    try {
      final response = await _client.functions.invoke(
        'delete-account',
        body: <String, String>{'password': password},
      );
      if (response.status == 200) return const AccountDeleted();
      return _refused(response.data);
    } on supabase.FunctionException catch (error) {
      return _refused(error.details);
    } on Object catch (error) {
      return AccountDeletionUnavailable(
        describeFailure(
          error,
          action: currentL10n.accDeleteFailedAction,
        ).message,
      );
    }
  }

  AccountDeletionResult _refused(Object? data) {
    final code = data is Map ? data['code'] as String? : null;
    final message = data is Map ? data['error'] as String? : null;

    return switch (code) {
      'invalid_password' => const AccountDeletionPasswordRefused(),
      'rate_limited' => AccountDeletionUnavailable(
        currentL10n.authTooManyAttempts,
      ),
      'unauthenticated' => AccountDeletionUnavailable(
        currentL10n.authSessionExpired,
      ),
      _ => AccountDeletionUnavailable(
        message == null
            ? currentL10n.accDeleteFailedAction
            : translateServerMessage(message, currentL10n),
      ),
    };
  }
}
