import '../../../core/i18n/l10n.dart';
import '../../../shared/widgets/wousson_icon.dart';

/// Ce qui declenche une alerte.
///
/// LES TROIS VALEURS SONT CELLES DE POSTGRESQL, au caractere pres. Le type
/// `notification_kind` les borne cote serveur ; ici on ne fait que les
/// nommer pour l'ecran.
enum NotificationKind {
  inventoryLow('inventory_low', WoussonGlyph.stocks),
  receivableOverdue('receivable_overdue', WoussonGlyph.creances),
  collectionMissing('collection_missing', WoussonGlyph.ponte);

  const NotificationKind(this.wireName, this.glyph);

  final String wireName;

  /// L'icone de la fonction concernee : la meme que dans le menu.
  final WoussonGlyph glyph;

  String labelIn(AppLocalizations l) => switch (this) {
    NotificationKind.inventoryLow => l.notifKindInventoryLow,
    NotificationKind.receivableOverdue => l.notifKindReceivableOverdue,
    NotificationKind.collectionMissing => l.notifKindCollectionMissing,
  };

  /// Lit une valeur venue de l'API.
  ///
  /// Retourne `null` sur une valeur inconnue plutot que de deviner : une
  /// alerte qu'on ne sait pas nommer ne s'affiche pas, elle ne s'affiche
  /// surtout pas sous le mauvais libelle.
  static NotificationKind? tryParse(String? value) {
    for (final kind in values) {
      if (kind.wireName == value) return kind;
    }
    return null;
  }
}

/// Par ou l'alerte part.
enum NotificationChannel {
  inApp('in_app'),
  email('email'),
  sms('sms');

  const NotificationChannel(this.wireName);

  final String wireName;

  String labelIn(AppLocalizations l) => switch (this) {
    NotificationChannel.inApp => l.notifChannelInApp,
    NotificationChannel.email => l.notifChannelEmail,
    NotificationChannel.sms => l.notifChannelSms,
  };

  /// Seul le canal interne est en service.
  ///
  /// L'e-mail et le SMS engagent un fournisseur et un cout par message :
  /// tant qu'aucun n'est branche, un interrupteur actif ferait croire a un
  /// envoi qui n'a pas lieu.
  bool get isDelivered => this == NotificationChannel.inApp;

  static NotificationChannel? tryParse(String? value) {
    for (final channel in values) {
      if (channel.wireName == value) return channel;
    }
    return null;
  }
}

/// Une alerte adressee a une personne.
class AppNotification {
  const AppNotification({
    required this.id,
    required this.kind,
    required this.title,
    required this.body,
    required this.occurredOn,
    required this.createdAt,
    this.readAt,
  });

  final String id;
  final NotificationKind kind;
  final String title;
  final String body;

  /// Le jour que l'alerte decrit, distinct de celui ou elle a ete produite.
  final DateTime occurredOn;

  final DateTime createdAt;
  final DateTime? readAt;

  bool get isUnread => readAt == null;
}

/// Un reglage : une alerte, un canal, un etat.
class NotificationPreference {
  const NotificationPreference({
    required this.kind,
    required this.channel,
    required this.enabled,
    required this.concerned,
  });

  final NotificationKind kind;
  final NotificationChannel channel;
  final bool enabled;

  /// Faux quand l'alerte ne concerne pas le role de l'utilisateur.
  ///
  /// LE SERVEUR REFUSE D'ENREGISTRER CE REGLAGE dans ce cas. L'ecran le
  /// masque plutot que de proposer un interrupteur qui repondra par une
  /// erreur.
  final bool concerned;
}
