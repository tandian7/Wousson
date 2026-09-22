import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart' as supabase;

import '../errors/server_messages.dart';
import '../errors/user_message.dart';
import '../i18n/l10n.dart';
import 'auth_repository.dart';
import 'auth_trace.dart';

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
          ? SignInFailed(currentL10n.authNoSession)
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
        describeFailure(
          error,
          action: currentL10n.authSignInFailedAction,
        ).message,
      );
    }
  }

  /// Demande le courriel par l'Edge Function, JAMAIS par le SDK.
  ///
  /// Le SDK Dart est en flux PKCE : `resetPasswordForEmail` range un jeton
  /// prefixe `pkce_`, que seul le navigateur ayant fait la demande peut
  /// verifier, il detient le `code_verifier`. Un serveur ne le peut pas,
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
          action: currentL10n.authRequestNotSentAction,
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
      'rate_limited' => PasswordResetUnavailable(
        currentL10n.authTooManyRequests,
      ),
      'invalid_request' => PasswordResetUnavailable(
        currentL10n.authAddressInvalid,
      ),
      _ => PasswordResetUnavailable(currentL10n.authRequestNotSentLater),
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
          message == null
              ? currentL10n.authPasswordRefused
              : translateServerMessage(message, currentL10n),
        ),
        _ => PasswordChangeUnavailable(
          message == null
              ? currentL10n.authPasswordNotChanged
              : translateServerMessage(message, currentL10n),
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
          message == null
              ? currentL10n.authPasswordRefused
              : translateServerMessage(message, currentL10n),
        ),
        _ => PasswordChangeUnavailable(
          message == null
              ? currentL10n.authPasswordNotChanged
              : translateServerMessage(message, currentL10n),
        ),
      };
    } on Object catch (error) {
      return PasswordChangeUnavailable(
        describeFailure(
          error,
          action: currentL10n.authPasswordNotChangedAction,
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

  /// Demande le changement par l'Edge Function, JAMAIS par le SDK.
  ///
  /// `updateUser(UserAttributes(email:))` joint un `code_challenge` : GoTrue
  /// range alors des jetons prefixes `pkce_`, verifiables par le seul
  /// navigateur ayant fait la demande. Le lien arrive dans une autre boite,
  /// souvent sur un autre appareil, et aucun serveur ne peut les verifier.
  /// Voir ADR-017.
  @override
  Future<EmailChangeRequestResult> requestEmailChange({
    required String email,
    required String currentPassword,
  }) async {
    final demandee = email.trim().toLowerCase();
    traceAuth('changement-adresse', '1. demande', detail: maskEmail(demandee));

    try {
      // `invoke` porte le jeton de la session courante : c'est lui qui
      // designe le compte a modifier. Aucune adresse actuelle ne sort d'ici.
      final response = await _client.functions.invoke(
        'request-email-change',
        body: <String, String>{'email': demandee, 'password': currentPassword},
      );

      if (response.status == 200) {
        final data = response.data;
        final pending = data is Map ? data['pending_email'] as String? : null;
        traceAuth(
          'changement-adresse',
          '2. courriel demande',
          detail: maskEmail(pending ?? demandee),
        );
        return EmailChangeRequested(pending ?? demandee);
      }

      return _demandeAdresseRefusee(response.data);
    } on supabase.FunctionException catch (error) {
      // Le SDK jette au lieu de rendre des que le statut sort de 2xx,
      // selon les versions. Les deux chemins menent au meme classement.
      return _demandeAdresseRefusee(error.details);
    } on Object catch (error) {
      traceAuth('changement-adresse', 'demande impossible', detail: '$error');
      return EmailChangeRequestUnavailable(
        describeFailure(
          error,
          action: currentL10n.authRequestNotSentAction,
        ).message,
      );
    }
  }

  /// Classement d'une reponse non-200 de `request-email-change`.
  ///
  /// Les messages sont ecrits ici, pas recopies de la reponse : ce qui
  /// s'affiche ne doit dependre que de nous. Deux exceptions, `email_taken`
  /// et `same_email`, ou le serveur est seul a savoir ce qu'il a vu.
  static EmailChangeRequestResult _demandeAdresseRefusee(Object? data) {
    final code = data is Map ? data['code'] as String? : null;
    final message = data is Map ? data['error'] as String? : null;
    traceAuth('changement-adresse', 'demande refusée', detail: code ?? '?');

    return switch (code) {
      'invalid_password' => const EmailChangePasswordRefused(),
      'invalid_email' => EmailChangeAddressRefused(
        currentL10n.authEmailInvalid,
      ),
      'same_email' => EmailChangeAddressRefused(currentL10n.authEmailSame),
      'email_taken' => EmailChangeAddressRefused(currentL10n.authEmailTaken),
      'email_rate_limited' => EmailChangeRequestUnavailable(
        currentL10n.authTooManyEmails,
      ),
      'rate_limited' => EmailChangeRequestUnavailable(
        currentL10n.authTooManyAttempts,
      ),
      'unauthenticated' => EmailChangeRequestUnavailable(
        currentL10n.authSessionExpired,
      ),
      _ => EmailChangeRequestUnavailable(
        message == null
            ? currentL10n.authRequestNotSent
            : translateServerMessage(message, currentL10n),
      ),
    };
  }

  @override
  Future<EmailChangeConfirmResult> confirmEmailChange(String tokenHash) async {
    traceAuth('changement-adresse', '3. lien ouvert');

    try {
      // Pas de session requise : la fonction est declaree
      // `verify_jwt = false` dans `supabase/config.toml`. Le lien s'ouvre
      // dans la nouvelle boite, souvent sur un autre appareil.
      final response = await _client.functions.invoke(
        'confirm-email-change',
        body: <String, String>{'token_hash': tokenHash},
      );

      if (response.status == 200) {
        final data = response.data;
        final email = data is Map ? data['email'] as String? : null;
        traceAuth(
          'changement-adresse',
          '4. adresse remplacée',
          detail: maskEmail(email),
        );
        await _rafraichirIdentite();
        return EmailChangeConfirmed(email);
      }

      return _confirmationRefusee(response.data);
    } on supabase.FunctionException catch (error) {
      return _confirmationRefusee(error.details);
    } on Object catch (error) {
      traceAuth(
        'changement-adresse',
        'confirmation impossible',
        detail: '$error',
      );
      return EmailChangeConfirmUnavailable(
        describeFailure(
          error,
          action: currentL10n.authChangeNotConfirmedAction,
        ).message,
      );
    }
  }

  /// Relit l'identite portee par la session locale, s'il y en a une.
  ///
  /// LE JETON EN COURS PORTE ENCORE L'ANCIENNE ADRESSE. La bascule a eu
  /// lieu cote serveur ; sans ce rafraichissement, l'ecran Compte
  /// continuerait d'afficher l'ancienne jusqu'a la prochaine rotation du
  /// jeton, et l'utilisateur croirait le changement manque.
  ///
  /// UN ECHEC ICI N'EN EST PAS UN. L'adresse EST changee : la personne qui
  /// ouvre le lien depuis un autre appareil n'a meme pas de session a
  /// rafraichir.
  Future<void> _rafraichirIdentite() async {
    if (_client.auth.currentSession == null) return;
    try {
      await _client.auth.refreshSession();
    } on Object catch (error) {
      traceAuth('changement-adresse', 'session non relue', detail: '$error');
    }
  }

  static EmailChangeConfirmResult _confirmationRefusee(Object? data) {
    final code = data is Map ? data['code'] as String? : null;
    final message = data is Map ? data['error'] as String? : null;
    traceAuth(
      'changement-adresse',
      'confirmation refusée',
      detail: code ?? '?',
    );

    return switch (code) {
      'pending_other_confirmation' => const EmailChangeAwaitingOther(),
      'invalid_token' || 'invalid_request' => const EmailChangeTokenRefused(),
      _ => EmailChangeConfirmUnavailable(
        message == null
            ? currentL10n.authChangeNotConfirmed
            : translateServerMessage(message, currentL10n),
      ),
    };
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
      // `new_email` est vide des que la bascule a eu lieu.
      pendingEmail: (user.newEmail?.isEmpty ?? true) ? null : user.newEmail,
    );
  }
}
