import 'package:supabase_flutter/supabase_flutter.dart' as supabase;

import 'user_context.dart';

/// Resout le contexte de l'utilisateur courant.
///
/// Un seul appel, une seule source. Le code precedent interrogeait
/// `organization_members`, puis `farms`, puis une fonction, et recomposait
/// le resultat cote client. Rien ne garantissait que cette recomposition
/// corresponde a ce que RLS accorde reellement.
abstract interface class UserContextRepository {
  Future<UserContext> resolve();
}

class SupabaseUserContextRepository implements UserContextRepository {
  const SupabaseUserContextRepository(this._client);

  final supabase.SupabaseClient _client;

  @override
  Future<UserContext> resolve() async {
    if (_client.auth.currentUser == null) {
      return const UserContext.signedOut();
    }

    final response = await _client.rpc<Map<String, Object?>?>(
      'current_user_context',
    );

    if (response == null) return const UserContext.signedOut();
    return UserContext.fromJson(response);
  }
}
