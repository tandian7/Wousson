import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../app/theme/wousson_colors.dart';
import '../../../app/theme/wousson_theme.dart';
import '../../../core/errors/user_message.dart';
import '../../../core/i18n/l10n.dart';
import '../../../shared/widgets/wousson_badge.dart';
import '../../../shared/widgets/wousson_button.dart';
import '../../../shared/widgets/wousson_card.dart';
import '../../../shared/widgets/wousson_empty_state.dart';
import '../../../shared/widgets/wousson_error_state.dart';
import '../../../shared/widgets/wousson_loader.dart';
import '../../../shared/widgets/wousson_notification.dart';
import '../../../shared/widgets/wousson_text_field.dart';
import '../data/whatsapp_support_repository.dart';
import '../domain/support_conversation.dart';

final supportConversationsProvider = FutureProvider<List<SupportConversation>>(
  (ref) => ref.watch(whatsappSupportRepositoryProvider).conversations(),
);

final supportMessagesProvider =
    FutureProvider.family<List<SupportMessage>, String>(
      (ref, id) => ref.watch(whatsappSupportRepositoryProvider).messages(id),
    );

/// Les conversations du robot WhatsApp, pour l'équipe Wousson (ADR-055).
class WhatsappSupportScreen extends ConsumerWidget {
  const WhatsappSupportScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final conversations = ref.watch(supportConversationsProvider);

    return conversations.when(
      loading: () => WoussonLoader(message: context.l10n.waDeskLoading),
      error: (error, _) => WoussonErrorState(
        title: context.l10n.waDeskUnavailableTitle,
        description: context.l10n.waDeskUnavailable,
        details: '$error',
        onRetry: () => ref.invalidate(supportConversationsProvider),
      ),
      data: (list) {
        if (list.isEmpty) {
          return WoussonEmptyState(
            icon: Icons.forum_outlined,
            title: context.l10n.waDeskEmptyTitle,
            description: context.l10n.waDeskEmpty,
          );
        }

        return RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(supportConversationsProvider);
            await ref.read(supportConversationsProvider.future);
          },
          child: ListView(
            padding: const EdgeInsets.all(WoussonSpacing.lg),
            children: <Widget>[
              for (final conversation in list) ...<Widget>[
                _ConversationCard(conversation: conversation),
                const SizedBox(height: WoussonSpacing.md),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _ConversationCard extends StatelessWidget {
  const _ConversationCard({required this.conversation});

  final SupportConversation conversation;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: WoussonColors.textMuted,
    );
    final when = conversation.lastActivityAt;

    return WoussonCard(
      title: conversation.phoneMasked,
      emphasis: conversation.status == SupportStatus.toHandle
          ? WoussonCardEmphasis.alert
          : WoussonCardEmphasis.neutral,
      onTap: () => context.go('/platform/whatsapp/${conversation.id}'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Wrap(
            spacing: WoussonSpacing.sm,
            runSpacing: WoussonSpacing.xs,
            children: <Widget>[
              SupportStatusBadge(status: conversation.status),
              if (conversation.isLinked)
                WoussonBadge(
                  label: context.l10n.waDeskLinked,
                  tone: WoussonBadgeTone.positive,
                ),
              if (conversation.unmatchedCount > 0)
                WoussonBadge(
                  label: context.l10n.waDeskUnmatched(
                    conversation.unmatchedCount,
                  ),
                  tone: WoussonBadgeTone.pending,
                ),
            ],
          ),
          if (conversation.lastBody != null) ...<Widget>[
            const SizedBox(height: WoussonSpacing.sm),
            Text(
              conversation.lastBody!,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodyMedium,
            ),
          ],
          const SizedBox(height: WoussonSpacing.xs),
          Row(
            children: <Widget>[
              if (when != null)
                Expanded(child: Text(_formatWhen(context, when), style: muted))
              else
                const Spacer(),
              const Icon(Icons.chevron_right, color: WoussonColors.textMuted),
            ],
          ),
        ],
      ),
    );
  }
}

class SupportStatusBadge extends StatelessWidget {
  const SupportStatusBadge({required this.status, super.key});

  final SupportStatus status;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return switch (status) {
      SupportStatus.toHandle => WoussonBadge(
        label: l10n.waDeskStatusToHandle,
        tone: WoussonBadgeTone.critical,
      ),
      SupportStatus.auto => WoussonBadge(label: l10n.waDeskStatusAuto),
      SupportStatus.closed => WoussonBadge(label: l10n.waDeskStatusClosed),
    };
  }
}

/// Une conversation : les échanges, la clôture et la réponse de l'équipe.
class WhatsappConversationScreen extends ConsumerWidget {
  const WhatsappConversationScreen({required this.conversationId, super.key});

  final String conversationId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final conversations = ref.watch(supportConversationsProvider);

    return conversations.when(
      loading: () => WoussonLoader(message: context.l10n.waDeskLoading),
      error: (error, _) => WoussonErrorState(
        title: context.l10n.waDeskUnavailableTitle,
        description: context.l10n.waDeskUnavailable,
        details: '$error',
        onRetry: () => ref.invalidate(supportConversationsProvider),
      ),
      data: (list) {
        final conversation = list
            .where((c) => c.id == conversationId)
            .firstOrNull;
        if (conversation == null) {
          return WoussonErrorState(
            title: context.l10n.waDeskNotFoundTitle,
            description: context.l10n.waDeskNotFound,
          );
        }
        return _Conversation(conversation: conversation);
      },
    );
  }
}

class _Conversation extends ConsumerStatefulWidget {
  const _Conversation({required this.conversation});

  final SupportConversation conversation;

  @override
  ConsumerState<_Conversation> createState() => _ConversationState();
}

class _ConversationState extends ConsumerState<_Conversation> {
  final TextEditingController _reply = TextEditingController();
  bool _sending = false;
  bool _closing = false;
  bool _windowClosedByServer = false;
  String? _replyError;

  SupportConversation get _conversation => widget.conversation;

  @override
  void dispose() {
    _reply.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    ref
      ..invalidate(supportConversationsProvider)
      ..invalidate(supportMessagesProvider(_conversation.id));
    await ref.read(supportMessagesProvider(_conversation.id).future);
  }

  Future<void> _close() async {
    setState(() => _closing = true);
    try {
      await ref.read(whatsappSupportRepositoryProvider).close(_conversation.id);
      if (!mounted) return;
      await _refresh();
    } on Object catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            describeFailure(
              error,
              action: context.l10n.waDeskCloseFailed,
            ).message,
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _closing = false);
    }
  }

  Future<void> _send() async {
    final body = _reply.text.trim();
    if (body.isEmpty) return;
    setState(() {
      _sending = true;
      _replyError = null;
    });
    try {
      await ref
          .read(whatsappSupportRepositoryProvider)
          .reply(_conversation.id, body);
      if (!mounted) return;
      _reply.clear();
      await _refresh();
    } on SupportReplyWindowClosed {
      if (mounted) setState(() => _windowClosedByServer = true);
    } on SupportReplyFailure catch (failure) {
      if (mounted) setState(() => _replyError = failure.message);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final messages = ref.watch(supportMessagesProvider(_conversation.id));
    final windowOpen =
        !_windowClosedByServer && _conversation.canReply(DateTime.now());

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(
            WoussonSpacing.lg,
            WoussonSpacing.lg,
            WoussonSpacing.lg,
            WoussonSpacing.sm,
          ),
          child: Wrap(
            spacing: WoussonSpacing.sm,
            runSpacing: WoussonSpacing.sm,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              Text(
                _conversation.phoneMasked,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              SupportStatusBadge(status: _conversation.status),
              if (_conversation.isLinked)
                WoussonBadge(
                  label: l10n.waDeskLinked,
                  tone: WoussonBadgeTone.positive,
                ),
              if (_conversation.status != SupportStatus.closed)
                WoussonButton.secondary(
                  label: l10n.waDeskClose,
                  icon: Icons.check_circle_outline,
                  loading: _closing,
                  onPressed: _closing ? null : _close,
                ),
            ],
          ),
        ),
        Expanded(
          child: messages.when(
            loading: () => WoussonLoader(message: l10n.waDeskMessagesLoading),
            error: (error, _) => WoussonErrorState(
              title: l10n.waDeskMessagesUnavailableTitle,
              description: l10n.waDeskMessagesUnavailable,
              details: '$error',
              onRetry: () =>
                  ref.invalidate(supportMessagesProvider(_conversation.id)),
            ),
            data: (list) => RefreshIndicator(
              onRefresh: _refresh,
              child: list.isEmpty
                  ? ListView(
                      padding: const EdgeInsets.all(WoussonSpacing.lg),
                      children: <Widget>[
                        Text(
                          l10n.waDeskMessagesEmpty,
                          style: Theme.of(context).textTheme.bodyMedium
                              ?.copyWith(color: WoussonColors.textMuted),
                        ),
                      ],
                    )
                  : ListView(
                      padding: const EdgeInsets.symmetric(
                        horizontal: WoussonSpacing.lg,
                        vertical: WoussonSpacing.sm,
                      ),
                      children: <Widget>[
                        for (final message in list) _Bubble(message: message),
                      ],
                    ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(WoussonSpacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              if (!windowOpen) ...<Widget>[
                WoussonNotification(
                  message: l10n.waDeskWindowClosed,
                  tone: WoussonNotificationTone.warning,
                ),
                const SizedBox(height: WoussonSpacing.sm),
              ],
              if (_replyError != null) ...<Widget>[
                WoussonNotification.error(message: _replyError!),
                const SizedBox(height: WoussonSpacing.sm),
              ],
              WoussonTextField(
                label: l10n.waDeskReplyLabel,
                controller: _reply,
                enabled: windowOpen && !_sending,
                maxLines: 4,
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: WoussonSpacing.sm),
              Align(
                alignment: Alignment.centerRight,
                child: WoussonButton.primary(
                  label: l10n.waDeskSend,
                  icon: Icons.send_outlined,
                  loading: _sending,
                  onPressed:
                      windowOpen && !_sending && _reply.text.trim().isNotEmpty
                      ? _send
                      : null,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.message});

  final SupportMessage message;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = context.l10n;
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: WoussonColors.textMuted,
    );
    final source = switch (message.source) {
      SupportSource.user => l10n.waDeskSourceUser,
      SupportSource.bot => l10n.waDeskSourceBot,
      SupportSource.admin => l10n.waDeskSourceAdmin,
    };

    return Align(
      alignment: message.inbound ? Alignment.centerLeft : Alignment.centerRight,
      child: FractionallySizedBox(
        widthFactor: 0.8,
        alignment: message.inbound
            ? Alignment.centerLeft
            : Alignment.centerRight,
        child: Container(
          margin: const EdgeInsets.symmetric(vertical: WoussonSpacing.xs),
          padding: const EdgeInsets.all(WoussonSpacing.md),
          decoration: BoxDecoration(
            color: message.inbound
                ? WoussonColors.white
                : WoussonColors.blueLightest,
            borderRadius: WoussonRadius.cardBorder,
            border: Border.all(color: WoussonColors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Wrap(
                spacing: WoussonSpacing.sm,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: <Widget>[
                  Text(source, style: muted),
                  if (message.notUnderstood)
                    WoussonBadge(
                      label: l10n.waDeskNotUnderstood,
                      tone: WoussonBadgeTone.pending,
                    ),
                ],
              ),
              const SizedBox(height: WoussonSpacing.xs),
              Text(message.body, style: theme.textTheme.bodyMedium),
              const SizedBox(height: WoussonSpacing.xs),
              Text(_formatWhen(context, message.createdAt), style: muted),
            ],
          ),
        ),
      ),
    );
  }
}

String _formatWhen(BuildContext context, DateTime value) => DateFormat.yMMMd(
  Localizations.localeOf(context).toLanguageTag(),
).add_Hm().format(value);
