/// La demande de suppression de l'organisation, telle que le serveur la
/// rend (ADR-026).
///
/// L'ECHEANCE VIENT DU SERVEUR. Le client ne connait pas le delai : il lit
/// la date a partir de laquelle l'equipe pourra executer.
class DeletionRequest {
  const DeletionRequest({this.requestedAt, this.effectiveAt, this.delayDays});

  factory DeletionRequest.fromJson(Map<String, Object?> json) =>
      DeletionRequest(
        requestedAt: _instant(json['requested_at']),
        effectiveAt: _instant(json['effective_at']),
        delayDays: (json['delay_days'] as num?)?.toInt(),
      );

  final DateTime? requestedAt;
  final DateTime? effectiveAt;

  /// Le temps laisse au responsable pour se raviser.
  final int? delayDays;

  bool get isPending => requestedAt != null;

  static DateTime? _instant(Object? value) =>
      value is String ? DateTime.tryParse(value)?.toLocal() : null;
}

/// Ce qu'une demande peut donner. Le mot de passe refuse se corrige en le
/// retapant ; le reste se dit tel quel.
sealed class DeletionRequestResult {
  const DeletionRequestResult();
}

class DeletionRequested extends DeletionRequestResult {
  const DeletionRequested(this.request);

  final DeletionRequest request;
}

class DeletionPasswordRefused extends DeletionRequestResult {
  const DeletionPasswordRefused();
}

class DeletionRequestUnavailable extends DeletionRequestResult {
  const DeletionRequestUnavailable(this.reason);

  final String reason;
}

/// Ce que donne la fermeture de son propre compte (ADR-039).
sealed class AccountDeletionResult {
  const AccountDeletionResult();
}

class AccountDeleted extends AccountDeletionResult {
  const AccountDeleted();
}

class AccountDeletionPasswordRefused extends AccountDeletionResult {
  const AccountDeletionPasswordRefused();
}

/// Le dernier responsable, une coupure, un quota : la raison se lit telle
/// quelle.
class AccountDeletionUnavailable extends AccountDeletionResult {
  const AccountDeletionUnavailable(this.reason);

  final String reason;
}
