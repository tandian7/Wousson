/// Le support WhatsApp vu par l'équipe Wousson (ADR-055).
///
/// Le numéro complet n'arrive jamais jusqu'ici : la vue ne livre que sa
/// forme masquée.
library;

enum SupportStatus {
  /// Le robot répond seul.
  auto,

  /// Le robot a passé la main : un humain doit lire.
  toHandle,

  /// L'équipe a clos l'échange, le robot reprend.
  closed;

  static SupportStatus fromCode(String? code) => switch (code) {
    'a_traiter' => SupportStatus.toHandle,
    'clos' => SupportStatus.closed,
    _ => SupportStatus.auto,
  };
}

/// Meta n'accepte une réponse libre que dans les 24 heures qui suivent le
/// dernier message de la personne.
const Duration supportReplyWindow = Duration(hours: 24);

class SupportConversation {
  const SupportConversation({
    required this.id,
    required this.phoneMasked,
    required this.status,
    required this.messageCount,
    required this.unmatchedCount,
    this.userId,
    this.lastInboundAt,
    this.escalatedAt,
    this.updatedAt,
    this.lastBody,
  });

  factory SupportConversation.fromJson(Map<String, Object?> json) =>
      SupportConversation(
        id: json['id']! as String,
        phoneMasked: json['phone_masked'] as String? ?? '',
        userId: json['user_id'] as String?,
        status: SupportStatus.fromCode(json['status'] as String?),
        lastInboundAt: _date(json['last_inbound_at']),
        escalatedAt: _date(json['escalated_at']),
        updatedAt: _date(json['updated_at']),
        messageCount: (json['message_count'] as num?)?.toInt() ?? 0,
        unmatchedCount: (json['unmatched_count'] as num?)?.toInt() ?? 0,
        lastBody: json['last_body'] as String?,
      );

  final String id;
  final String phoneMasked;
  final String? userId;
  final SupportStatus status;
  final DateTime? lastInboundAt;
  final DateTime? escalatedAt;
  final DateTime? updatedAt;
  final int messageCount;
  final int unmatchedCount;
  final String? lastBody;

  /// Le numéro est relié à un compte Wousson (ADR-052).
  bool get isLinked => userId != null;

  /// Date affichée sur la liste : le dernier message reçu, à défaut la
  /// dernière modification.
  DateTime? get lastActivityAt => lastInboundAt ?? updatedAt;

  bool canReply(DateTime now) =>
      lastInboundAt != null &&
      now.difference(lastInboundAt!) < supportReplyWindow;

  static DateTime? _date(Object? value) =>
      value is String ? DateTime.tryParse(value)?.toLocal() : null;
}

/// « À traiter » d'abord, puis le dernier message reçu le plus récent.
List<SupportConversation> sortForDesk(Iterable<SupportConversation> input) {
  final list = input.toList();
  list.sort((a, b) {
    final aFirst = a.status == SupportStatus.toHandle ? 0 : 1;
    final bFirst = b.status == SupportStatus.toHandle ? 0 : 1;
    if (aFirst != bFirst) return aFirst - bFirst;
    final aDate = a.lastInboundAt;
    final bDate = b.lastInboundAt;
    if (aDate == null && bDate == null) return 0;
    if (aDate == null) return 1;
    if (bDate == null) return -1;
    return bDate.compareTo(aDate);
  });
  return list;
}

enum SupportSource {
  /// La personne qui écrit.
  user,

  /// Le robot.
  bot,

  /// Un membre de l'équipe Wousson.
  admin;

  static SupportSource fromCode(String? code) => switch (code) {
    'bot' => SupportSource.bot,
    'admin' => SupportSource.admin,
    _ => SupportSource.user,
  };
}

class SupportMessage {
  const SupportMessage({
    required this.id,
    required this.conversationId,
    required this.inbound,
    required this.body,
    required this.source,
    required this.createdAt,
    this.matchedTopic,
  });

  factory SupportMessage.fromJson(Map<String, Object?> json) => SupportMessage(
    id: json['id']! as String,
    conversationId: json['conversation_id']! as String,
    inbound: json['direction'] == 'in',
    body: json['body'] as String? ?? '',
    source: SupportSource.fromCode(json['source'] as String?),
    matchedTopic: json['matched_topic'] as String?,
    createdAt:
        DateTime.tryParse(json['created_at'] as String? ?? '')?.toLocal() ??
        DateTime.fromMillisecondsSinceEpoch(0),
  );

  final String id;
  final String conversationId;
  final bool inbound;
  final String body;
  final SupportSource source;
  final String? matchedTopic;
  final DateTime createdAt;

  /// Une question que le menu du robot ne couvre pas.
  bool get notUnderstood => inbound && matchedTopic == null;
}
