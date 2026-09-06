import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart' as supabase;

import '../errors/user_message.dart';
import 'auth_repository.dart';

/// Implementation adossee a Supabase Auth.
///
/// Seul fichier de l'application a connaitre le SDK d'authentification.
class SupabaseAuthRepository implements AuthRepository {
  SupabaseAuthRepository(this._client);

  final supabase.SupabaseClient _client;

  @override
  AuthUser? get currentUser => _toUser(_client.auth.currentUser);

  @override
  Stream<AuthUser?> get userChanges => _client.auth.onAuthStateChange.map(
    (state) => _toUser(state.session?.user),
  );

  @override
  Stream<void> get passwordRecoveries => _client.auth.onAuthStateChange
      .where(
        (state) => state.event == supabase.AuthChangeEvent.passwordRecovery,
      )
      .map((_) {});

  @override
  Future<SignInResult> signInWithPassword({
    required String email,
    required String password,
  }) async {
    try {
      final response = await _client.auth.signInWithPassword(
        email: email.trim().toLowerCase(),
        password: password,
      );
      final user = _toUser(response.user);
      return user == null
          ? const SignInFailed('session absente de la reponse')
          : SignInSucceeded(user);
    } on supabase.AuthApiException catch (error) {
      // 400 et 401 couvrent les identifiants refuses et le compte non
      // confirme. On ne distingue pas les cas dans le message rendu.
      final status = int.tryParse(error.statusCode ?? '') ?? 0;
      if (status == 400 || status == 401) return const SignInRejected();
      return SignInFailed(error.message);
    } on supabase.AuthRetryableFetchException catch (error) {
      return SignInUnavailable(error.message);
    } on supabase.AuthException catch (error) {
      return SignInFailed(error.message);
    } on Object catch (error) {
      // Coupure reseau, delai depasse. Reessayer a du sens.
      //
      // LE MOTIF EST CLASSIFIE, PAS RECOPIE. `SignInUnavailable` est un
      // objet du domaine : rien ne garantit qu'un ecran ne l'affichera
      // pas un jour, et y ranger `toString()` serait y ranger une fuite
      // en attente.
      return SignInUnavailable(
        describeFailure(error, action: 'La connexion a echoue.').message,
      );
    }
  }

  /// Demande le courriel par l'Edge Function, JAMAIS par le SDK.
  ///
  /// Le SDK Dart est en flux PKCE : `resetPasswordForEmail` range un jeton
  /// prefixe `pkce_`, que seul le navigateur ayant fait la demande peut
  /// verifier -- il detient le `code_verifier`. Un serveur ne le peut pas,
  /// et c'est justement ce que `reset-password` doit faire pour n'ouvrir
  /// aucune session. La demande passe donc par le serveur, dont le client
  /// JS est en flux implicite et range un condensat nu.
  ///
  /// SEULE L'ADRESSE SORT D'ICI. Ni mot de passe, ni jeton, ni cle.
  @override
  Future<PasswordResetResult> requestPasswordReset(String email) async {
    try {
      final response = await _client.functions.invoke(
        'request-password-reset',
        body: <String, String>{'email': email.trim().toLowerCase()},
      );

      if (response.status == 200) return const PasswordResetRequested();
      return _demandeRefusee(response.data);
    } on supabase.FunctionException catch (error) {
      // Le SDK jette des que le statut sort de 2xx. Meme classement.
      return _demandeRefusee(error.details);
    } on Object catch (error) {
      // Coupure reseau, delai depasse. On ne pretend pas que c'est parti.
      //
      // CELUI-CI EST AFFICHE : `password_reset_sheet` rend `reason` tel
      // quel. L'exception n'y arrive donc jamais brute.
      return PasswordResetUnavailable(
        describeFailure(
          error,
          action: 'La demande n a pas pu etre transmise.',
        ).message,
      );
    }
  }

  /// Classement d'une reponse non-200 de `request-password-reset`.
  ///
  /// AUCUN CAS « ADRESSE INCONNUE », et il n'en existe pas cote serveur non
  /// plus : la fonction repond `ok` a une adresse sans compte. Distinguer
  /// les deux ferait de l'ecran un annuaire.
  ///
  /// Les messages sont ecrits ici, pas recopies de la reponse : ce qui
  /// s'affiche ne doit dependre que de nous.
  static PasswordResetResult _demandeRefusee(Object? data) {
    final code = data is Map ? data['code'] as String? : null;

    return switch (code) {
      'rate_limited' => const PasswordResetUnavailable(
        'Trop de demandes en peu de temps. Reessayez dans une heure.',
      ),
      'invalid_request' => const PasswordResetUnavailable(
        'Cette adresse ne semble pas valide.',
      ),
      _ => const PasswordResetUnavailable(
        'La demande n a pas pu etre transmise. Reessayez dans un moment.',
      ),
    };
  }

  @override
  Future<PasswordChangeResult> changePasswordWithToken({
    required String tokenHash,
    required String password,
  }) async {
    try {
      // `invoke` porte la cle publiable, pas de session : la fonction est
      // declaree `verify_jwt = false` dans `supabase/config.toml`.
      final response = await _client.functions.invoke(
        'reset-password',
        body: <String, String>{'token_hash': tokenHash, 'password': password},
      );

      if (response.status == 200) return const PasswordChanged();

      final data = response.data;
      final code = data is Map ? data['code'] as String? : null;
      final message = data is Map ? data['error'] as String? : null;

      return switch (code) {
        'invalid_token' ||
        'invalid_request' => const PasswordChangeTokenRefused(),
        'weak_password' => PasswordChangeRejected(
          message ?? 'Ce mot de passe est refuse. Choisissez-en un autre.',
        ),
        _ => PasswordChangeUnavailable(
          message ?? 'Le mot de passe n a pas pu etre change. Reessayez.',
        ),
      };
    } on supabase.FunctionException catch (error) {
      // Le SDK jette au lieu de rendre des que le statut sort de 2xx,
      // selon les versions. Les deux chemins menent au meme classement.
      final details = error.details;
      final code = details is Map ? details['code'] as String? : null;
      final message = details is Map ? details['error'] as String? : null;

      return switch (code) {
        'invalid_token' ||
        'invalid_request' => const PasswordChangeTokenRefused(),
        'weak_password' => PasswordChangeRejected(
          message ?? 'Ce mot de passe est refuse. Choisissez-en un autre.',
        ),
        _ => PasswordChangeUnavailable(
          message ?? 'Le mot de passe n a pas pu etre change. Reessayez.',
        ),
      };
    } on Object catch (error) {
      return PasswordChangeUnavailable(
        describeFailure(
          error,
          action: 'Le mot de passe n a pas pu etre change.',
        ).message,
      );
    }
  }

  @override
  Future<void> updatePassword(
    String password, {
    String? currentPassword,
  }) async {
    await _client.auth.updateUser(
      supabase.UserAttributes(
        password: password,
        currentPassword: currentPassword,
      ),
    );
  }

  @override
  Future<void> signOut() => _client.auth.signOut();

  @override
  Future<void> signOutOtherSessions() =>
      _client.auth.signOut(scope: supabase.SignOutScope.others);

  AuthUser? _toUser(supabase.User? user) {
    if (user == null) return null;
    return AuthUser(
      id: user.id,
      email: user.email,
      // `new_email` est vide des que les deux confirmations sont faites.
      pendingEmail: (user.newEmail?.isEmpty ?? true) ? null : user.newEmail,
    );
  }
}
