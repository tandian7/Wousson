import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart' as supabase;

import '../config/app_config.dart';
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

  @override
  Future<PasswordResetResult> requestPasswordReset(String email) async {
    try {
      await _client.auth.resetPasswordForEmail(
        email.trim().toLowerCase(),
        // Vide : Supabase retombe sur l'URL du site configuree dans le
        // tableau de bord. Passer une chaine vide la ferait refuser.
        redirectTo: AppConfig.passwordResetRedirect.isEmpty
            ? null
            : AppConfig.passwordResetRedirect,
      );
      return const PasswordResetRequested();
    } on supabase.AuthApiException catch (error) {
      // 422 et 400 couvrent l'adresse mal formee et l'adresse inconnue.
      // On repond « demande transmise » quand meme : distinguer les deux
      // ferait de cet ecran un moyen de savoir quels comptes existent.
      //
      // Le quota d'envoi (429), lui, se dit : l'utilisateur doit savoir
      // qu'il n'aura pas de courriel avant un moment.
      final status = int.tryParse(error.statusCode ?? '') ?? 0;
      if (status == 429) {
        return const PasswordResetUnavailable(
          'Trop de demandes en peu de temps. Reessayez dans une heure.',
        );
      }
      return const PasswordResetRequested();
    } on supabase.AuthRetryableFetchException catch (error) {
      return PasswordResetUnavailable(error.message);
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
  Future<void> updatePassword(String password) async {
    await _client.auth.updateUser(supabase.UserAttributes(password: password));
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
