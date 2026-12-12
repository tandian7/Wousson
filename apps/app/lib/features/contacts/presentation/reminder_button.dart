import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:uuid/uuid.dart';

import '../../../app/providers.dart';
import '../../../app/theme/wousson_colors.dart';
import '../../../core/errors/user_message.dart';
import '../../../core/i18n/l10n.dart';
import '../../../core/permissions/permissions.dart';
import '../../documents/presentation/document_providers.dart';
import '../../insights/presentation/metric_widgets.dart' show formatAmount;
import '../domain/contact.dart';
import '../domain/receivable_reminder.dart';
import 'contacts_providers.dart';

/// « Relancer » un client (ADR-050).
///
/// La trace s'écrit AVANT d'ouvrir WhatsApp : si elle échoue, rien ne
/// s'ouvre. Une relance sans trace recréerait le doublon qu'elle évite.
class ReminderButton extends ConsumerStatefulWidget {
  const ReminderButton({
    required this.contactId,
    this.compact = false,
    this.nothingDue = false,
    super.key,
  });

  final String contactId;

  /// Aucun montant dû : le bouton reste visible, éteint, et dit pourquoi.
  final bool nothingDue;

  /// Icône seule, pour une ligne de l'écran Créances.
  final bool compact;

  @override
  ConsumerState<ReminderButton> createState() => _ReminderButtonState();
}

class _ReminderButtonState extends ConsumerState<ReminderButton> {
  bool _busy = false;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    if (!ref.watch(accessProvider).can(Permissions.receivablesRemind)) {
      return const SizedBox.shrink();
    }
    final contact = ref
        .watch(contactsProvider)
        .value
        ?.where((c) => c.id == widget.contactId)
        .firstOrNull;
    if (contact == null) return const SizedBox.shrink();

    // Visible mais désactivé : un bouton absent passerait pour un droit
    // manquant.
    final noPhone = contact.phone == null;
    final reason = widget.nothingDue
        ? l.remindNothingDueYet
        : noPhone
        ? l.remindNoPhone
        : null;
    final onPressed = _busy || reason != null ? null : () => _remind(contact);
    final tooltip = reason ?? l.remindAction;

    if (widget.compact) {
      return IconButton(
        tooltip: tooltip,
        onPressed: onPressed,
        icon: _busy
            ? const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : const Icon(Icons.campaign_outlined, size: 20),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        OutlinedButton.icon(
          onPressed: onPressed,
          icon: const Icon(Icons.campaign_outlined, size: 18),
          label: Text(_busy ? l.remindPreparing : l.remindAction),
        ),
        if (reason != null)
          Text(
            reason,
            style: Theme.of(
              context,
            ).textTheme.bodySmall?.copyWith(color: WoussonColors.textMuted),
          ),
      ],
    );
  }

  Future<void> _remind(Contact contact) async {
    final l = context.l10n;
    final operationId = const Uuid().v4();

    final channel = await _pickChannel();
    if (channel == null || !mounted) return;

    final last = ref.read(lastRemindersProvider).value?[contact.id];
    if (last != null && last.isRecent(DateTime.now())) {
      final again = await _confirmAgain(contact.name);
      if (!again || !mounted) return;
    }

    setState(() => _busy = true);
    try {
      final repository = ref.read(contactsRepositoryProvider);
      final sales = await repository.unpaidSales(contact.id);
      if (sales.isEmpty) {
        _say(l.remindNothingDue);
        return;
      }
      final farms = await ref.read(accessibleFarmsProvider.future);
      final issuer = await ref
          .read(legalIdentityProvider.future)
          .catchError((Object _) => null);

      final message = composeReminderMessage(
        l: l,
        customerName: contact.name,
        sales: sales,
        farmNames: <String, String>{for (final f in farms) f.id: f.name},
        day: DateFormat.yMd(l.localeName).format,
        amount: formatAmount,
        signature: issuer?.headerName,
      );

      try {
        await repository.recordReminder(
          contactId: contact.id,
          channel: channel,
          operationId: operationId,
        );
      } on Object catch (error) {
        _say(describeFailure(error, action: l.remindFailed).message);
        return;
      }
      ref.invalidate(lastRemindersProvider);

      final opened = await _open(channel.uri(contact.phone!, message));
      if (!opened) _say(l.remindOpenFailed);
    } on Object catch (error) {
      _say(describeFailure(error, action: l.remindFailed).message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<bool> _open(Uri uri) async {
    try {
      return await launchUrl(uri, mode: LaunchMode.externalApplication);
    } on Object {
      return false;
    }
  }

  Future<ReminderChannel?> _pickChannel() {
    final l = context.l10n;
    return showModalBottomSheet<ReminderChannel>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            ListTile(
              title: Text(
                l.remindChooseChannel,
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            ListTile(
              leading: const Icon(Icons.chat_outlined),
              title: Text(l.remindWhatsapp),
              onTap: () => Navigator.of(context).pop(ReminderChannel.whatsapp),
            ),
            ListTile(
              leading: const Icon(Icons.sms_outlined),
              title: Text(l.remindSms),
              onTap: () => Navigator.of(context).pop(ReminderChannel.sms),
            ),
          ],
        ),
      ),
    );
  }

  Future<bool> _confirmAgain(String name) async =>
      await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          content: Text(context.l10n.remindRecentWarning(name)),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: Text(MaterialLocalizations.of(context).cancelButtonLabel),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: Text(context.l10n.remindAnyway),
            ),
          ],
        ),
      ) ??
      false;

  void _say(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), duration: const Duration(seconds: 6)),
    );
  }
}

/// « Relancé il y a 3 jours par Mariama ». Rien si le client n'a jamais
/// été relancé.
class LastReminderLine extends ConsumerWidget {
  const LastReminderLine({required this.contactId, super.key});

  final String contactId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final last = ref.watch(lastRemindersProvider).value?[contactId];
    if (last == null) return const SizedBox.shrink();

    final days = DateUtils.dateOnly(
      DateTime.now(),
    ).difference(DateUtils.dateOnly(last.createdAt.toLocal())).inDays;
    final when = switch (days) {
      <= 0 => l.remindWhenToday,
      1 => l.remindWhenYesterday,
      _ => l.remindWhenDays(days),
    };
    final author = last.authorName;

    return Text(
      author == null ? l.remindLast(when) : l.remindLastBy(when, author),
      style: Theme.of(
        context,
      ).textTheme.bodySmall?.copyWith(color: WoussonColors.textMuted),
    );
  }
}
