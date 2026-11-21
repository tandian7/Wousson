import 'package:supabase_flutter/supabase_flutter.dart' as supabase;

import '../../../core/errors/user_message.dart';
import '../../../core/i18n/l10n.dart';
import '../../../core/permissions/roles.dart';

/// Issue d'une demande d'inscription.
sealed class SignupResult {
  const SignupResult();
}

/// La demande est partie. On ne sait pas, et on ne dit pas, si l'adresse
/// avait deja un compte : le serveur repond pareil dans les deux cas.
final class SignupRequested extends SignupResult {
  const SignupRequested();
}

/// Les conditions ont change depuis l'ouverture de l'ecran.
final class SignupTermsOutdated extends SignupResult {
  const SignupTermsOutdated();
}

final class SignupRefused extends SignupResult {
  const SignupRefused(this.reason);

  /// Phrase a afficher telle quelle.
  final String reason;
}

/// Issue d'une confirmation d'adresse.
sealed class SignupConfirmResult {
  const SignupConfirmResult();
}

final class SignupConfirmed extends SignupConfirmResult {
  const SignupConfirmed();
}

final class SignupTokenRefused extends SignupConfirmResult {
  const SignupTokenRefused();
}

final class SignupConfirmUnavailable extends SignupConfirmResult {
  const SignupConfirmUnavailable(this.reason);

  final String reason;
}

/// L'inscription en libre-service, de la demande a l'organisation (ADR-023).
///
/// AUCUN LIEN N'OUVRE DE SESSION. La demande et la confirmation passent par
/// deux Edge Functions ; l'utilisateur se connecte ensuite avec son mot de
/// passe, comme apres une reinitialisation (ADR-014).
abstract interface class SignupRepository {
  /// Cree le compte et fait partir le courriel de confirmation.
  Future<SignupResult> requestSignup({
    required String email,
    required String password,
  });

  /// Confirme l'adresse a partir du jeton du courriel.
  Future<SignupConfirmResult> confirmSignup(String tokenHash);

  /// Accepte les versions en vigueur des conditions d'utilisation.
  Future<void> acceptLegalDocuments();

  /// Cree l'organisation de l'appelant, sa premiere ferme et son essai.
  ///
  /// [operationId] rend l'appel rejouable : une reponse perdue suivie d'un
  /// nouvel appui ne cree pas deux organisations. [fullName] est le nom
  /// que porteront ses saisies : le profil le prend.
  Future<void> createOwnOrganization({
    required String fullName,
    required String name,
    required String farmName,
    required Set<MemberDuty> duties,
    required String operationId,
  });
}

class SupabaseSignupRepository implements SignupRepository {
  const SupabaseSignupRepository(this._client);

  final supabase.SupabaseClient _client;

  @override
  Future<SignupResult> requestSignup({
    required String email,
    required String password,
  }) async {
    try {
      // LA VERSION ACCEPTEE EST CELLE QU'ON LIT MAINTENANT. Le serveur la
      // compare a celle en vigueur : un ecran reste ouvert pendant une
      // publication ne fait pas accepter un texte perime.
      final versions = await _client.rpc<List<dynamic>>(
        'legal_versions_in_force',
      );
      final terms = versions.cast<Map<String, dynamic>>().firstWhere(
        (v) => v['code'] == 'terms',
      );

      final response = await _client.functions.invoke(
        'request-signup',
        body: <String, String>{
          'email': email.trim().toLowerCase(),
          'password': password,
          'terms_version': terms['version'] as String,
        },
      );
      if (response.status == 200) return const SignupRequested();
      return _refus(response.data);
    } on supabase.FunctionException catch (error) {
      return _refus(error.details);
    } on Object catch (error) {
      return SignupRefused(
        describeFailure(error, action: currentL10n.signupNotSentAction).message,
      );
    }
  }

  static SignupResult _refus(Object? data) {
    final code = data is Map ? data['code'] as String? : null;
    return switch (code) {
      'terms_outdated' => const SignupTermsOutdated(),
      'weak_password' => SignupRefused(currentL10n.signupPasswordRefused),
      'invalid_request' => SignupRefused(currentL10n.authAddressInvalid),
      'rate_limited' => SignupRefused(currentL10n.signupTooManyRequests),
      _ => SignupRefused(currentL10n.signupNotSentLater),
    };
  }

  @override
  Future<SignupConfirmResult> confirmSignup(String tokenHash) async {
    try {
      final response = await _client.functions.invoke(
        'confirm-signup',
        body: <String, String>{'token_hash': tokenHash},
      );
      if (response.status == 200) return const SignupConfirmed();
      return _confirmationRefusee(response.data);
    } on supabase.FunctionException catch (error) {
      return _confirmationRefusee(error.details);
    } on Object catch (error) {
      return SignupConfirmUnavailable(
        describeFailure(
          error,
          action: currentL10n.signupConfirmFailedAction,
        ).message,
      );
    }
  }

  static SignupConfirmResult _confirmationRefusee(Object? data) {
    final code = data is Map ? data['code'] as String? : null;
    return code == 'invalid_token'
        ? const SignupTokenRefused()
        : SignupConfirmUnavailable(currentL10n.signupConfirmLater);
  }

  @override
  Future<void> acceptLegalDocuments() async {
    await _client.rpc<Object?>('accept_legal_documents');
  }

  @override
  Future<void> createOwnOrganization({
    required String fullName,
    required String name,
    required String farmName,
    required Set<MemberDuty> duties,
    required String operationId,
  }) async {
    await _client.rpc<Object?>(
      'create_own_organization',
      params: <String, Object?>{
        'p_name': name.trim(),
        'p_farm_name': farmName.trim(),
        'p_operation_id': operationId,
        'p_duties': <String>[for (final duty in duties) duty.wireName],
        'p_full_name': fullName.trim(),
      },
    );
  }
}
