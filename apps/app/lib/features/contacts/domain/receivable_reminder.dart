import 'package:flutter/foundation.dart';

import '../../../l10n/generated/app_localizations.dart';

/// Par où part la relance (ADR-050). L'utilisateur envoie lui-même.
enum ReminderChannel {
  whatsapp('whatsapp'),
  sms('sms');

  const ReminderChannel(this.wireName);

  final String wireName;

  static ReminderChannel fromWire(String value) =>
      values.firstWhere((c) => c.wireName == value);

  /// Le message déjà écrit, adressé à [phone] (format international).
  Uri uri(String phone, String message) {
    final body = Uri.encodeComponent(message);
    return switch (this) {
      ReminderChannel.whatsapp => Uri.parse(
        'https://wa.me/${phone.replaceFirst('+', '')}?text=$body',
      ),
      ReminderChannel.sms => Uri.parse('sms:$phone?body=$body'),
    };
  }
}

/// La trace d'une relance ouverte. Elle ne dit pas que le message est parti.
@immutable
class ReceivableReminder {
  const ReceivableReminder({
    required this.id,
    required this.contactId,
    required this.channel,
    required this.outstandingAmount,
    required this.currency,
    required this.createdAt,
    this.createdBy,
    this.authorName,
  });

  factory ReceivableReminder.fromRow(
    Map<String, dynamic> row, {
    String? authorName,
  }) => ReceivableReminder(
    id: row['id'] as String,
    contactId: row['contact_id'] as String,
    channel: ReminderChannel.fromWire(row['channel'] as String),
    outstandingAmount: (row['outstanding_amount'] as num).toDouble(),
    currency: row['currency'] as String,
    createdAt: DateTime.parse(row['created_at'] as String),
    createdBy: row['created_by'] as String?,
    authorName: authorName,
  );

  final String id;
  final String contactId;
  final ReminderChannel channel;
  final double outstandingAmount;
  final String currency;
  final DateTime createdAt;
  final String? createdBy;
  final String? authorName;

  /// Moins de 24 heures : l'écran prévient avant une nouvelle relance.
  bool isRecent(DateTime now) =>
      now.difference(createdAt) < const Duration(hours: 24);
}

/// Une vente du client qui n'est pas soldée, dans une ferme du membre.
@immutable
class UnpaidSale {
  const UnpaidSale({
    required this.farmId,
    required this.occurredOn,
    required this.outstanding,
    required this.currency,
  });

  factory UnpaidSale.fromRow(Map<String, dynamic> row) => UnpaidSale(
    farmId: row['farm_id'] as String,
    occurredOn: DateTime.parse(row['occurred_on'] as String),
    outstanding: (row['outstanding_amount'] as num).toDouble(),
    currency: row['currency'] as String,
  );

  final String farmId;
  final DateTime occurredOn;
  final double outstanding;
  final String currency;
}

/// Le message de relance, dans la langue du compte (ADR-022).
///
/// Une ligne par vente, de la plus ancienne à la plus récente, puis le
/// total. Le montant que la base enregistre est recalculé par elle : ce
/// texte n'est que ce que le client lira.
String composeReminderMessage({
  required AppLocalizations l,
  required String customerName,
  required List<UnpaidSale> sales,
  required Map<String, String> farmNames,
  required String Function(DateTime) day,
  required String Function(double amount, String currency) amount,
  String? signature,
}) {
  final ordered = <UnpaidSale>[...sales]
    ..sort((a, b) => a.occurredOn.compareTo(b.occurredOn));
  final currency = ordered.isEmpty ? '' : ordered.first.currency;
  final total = ordered.fold<double>(0, (sum, s) => sum + s.outstanding);

  return <String>[
    l.remindGreeting(customerName),
    '',
    l.remindIntro,
    for (final s in ordered)
      '- ${l.remindLine(day(s.occurredOn), farmNames[s.farmId] ?? '', amount(s.outstanding, s.currency))}',
    '',
    l.remindTotal(amount(total, currency)),
    '',
    l.remindClosing,
    ?signature,
  ].join('\n');
}
