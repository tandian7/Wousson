import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/providers.dart';
import '../../../../app/theme/wousson_colors.dart';
import '../../../../app/theme/wousson_theme.dart';
import '../../../../core/errors/user_message.dart';
import '../../../../core/i18n/l10n.dart';
import '../../../../core/permissions/permissions.dart';
import '../../../../shared/widgets/wousson_button.dart';
import '../../../../shared/widgets/wousson_loader.dart';
import '../../../../shared/widgets/wousson_notification.dart';
import '../../../../shared/widgets/wousson_text_field.dart';
import '../../domain/deletion_request.dart';
import 'settings_shared.dart';

/// Demander la suppression de l'organisation, ou annuler la demande
/// (ADR-026).
///
/// RIEN N'EST EFFACE D'ICI. Le geste pose une date ; l'ecran dit laquelle,
/// et laisse annuler jusque-la. Les magasins d'applications exigent que ce
/// geste se trouve dans l'application elle-meme.
///
/// LE MOT DE PASSE PART AVEC LA DEMANDE : c'est le serveur qui le verifie.
class DeletionSection extends ConsumerStatefulWidget {
  const DeletionSection({super.key});

  @override
  ConsumerState<DeletionSection> createState() => _DeletionSectionState();
}

class _DeletionSectionState extends ConsumerState<DeletionSection> {
  final TextEditingController _password = TextEditingController();

  bool _asking = false;
  bool _busy = false;
  String? _error;
  String? _passwordError;
  bool _cancelled = false;

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  Future<void> _request() async {
    setState(() {
      _busy = true;
      _error = null;
      _passwordError = null;
      _cancelled = false;
    });

    final result = await ref
        .read(organizationDeletionRepositoryProvider)
        .request(_password.text);
    if (!mounted) return;

    switch (result) {
      case DeletionRequested():
        _password.clear();
        ref.invalidate(deletionRequestProvider);
        setState(() {
          _busy = false;
          _asking = false;
        });
      case DeletionPasswordRefused():
        setState(() {
          _busy = false;
          _passwordError = context.l10n.delPasswordWrong;
        });
      case DeletionRequestUnavailable(:final reason):
        setState(() {
          _busy = false;
          _error = reason;
        });
    }
  }

  Future<void> _cancel() async {
    setState(() {
      _busy = true;
      _error = null;
      _cancelled = false;
    });

    try {
      await ref.read(organizationDeletionRepositoryProvider).cancel();
      ref.invalidate(deletionRequestProvider);
      if (!mounted) return;
      setState(() {
        _busy = false;
        _cancelled = true;
      });
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = describeFailure(
          error,
          action: context.l10n.delCancelFailedAction,
        ).message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!ref.watch(accessProvider).can(Permissions.organizationsDelete)) {
      return const SizedBox.shrink();
    }

    final l = context.l10n;
    final status = ref.watch(deletionRequestProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        const SizedBox(height: WoussonSpacing.xl),
        const Divider(),
        const SizedBox(height: WoussonSpacing.lg),
        PanelSection(label: l.delTitle),
        status.when(
          loading: () => const WoussonLoader.inline(),
          error: (error, _) => WoussonNotification.error(
            message: describeFailure(
              error,
              action: l.delStatusFailedAction,
            ).message,
            action: WoussonButton.secondary(
              label: l.commonRetry,
              onPressed: () => ref.invalidate(deletionRequestProvider),
            ),
          ),
          data: (request) => request == null
              ? const SizedBox.shrink()
              : _content(context, request),
        ),
      ],
    );
  }

  Widget _content(BuildContext context, DeletionRequest request) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final effective = request.effectiveAt;
    final delay = request.delayDays;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        if (request.isPending && effective != null) ...<Widget>[
          WoussonNotification(
            tone: WoussonNotificationTone.warning,
            message: l.delPending(
              MaterialLocalizations.of(context).formatShortDate(effective),
            ),
          ),
          const SizedBox(height: WoussonSpacing.md),
          WoussonButton.secondary(
            label: l.delCancelAction,
            loading: _busy,
            onPressed: _busy ? null : _cancel,
          ),
        ] else ...<Widget>[
          Text(l.delExplain, style: theme.textTheme.bodyMedium),
          if (delay != null)
            Text(l.delExplainDelay(delay), style: theme.textTheme.bodyMedium),
          const SizedBox(height: WoussonSpacing.md),
          if (_cancelled) ...<Widget>[
            WoussonNotification(
              tone: WoussonNotificationTone.success,
              message: l.delCancelled,
            ),
            const SizedBox(height: WoussonSpacing.md),
          ],
          if (!_asking)
            WoussonButton.secondary(
              label: l.delAction,
              onPressed: () => setState(() {
                _asking = true;
                _cancelled = false;
              }),
            )
          else ...<Widget>[
            Text(
              l.delPasswordPrompt,
              style: theme.textTheme.bodySmall?.copyWith(
                color: WoussonColors.textMuted,
              ),
            ),
            const SizedBox(height: WoussonSpacing.sm),
            WoussonTextField(
              label: l.delPassword,
              controller: _password,
              obscureText: true,
              enabled: !_busy,
              errorText: _passwordError,
              autofillHints: const <String>[AutofillHints.password],
              onChanged: (_) => setState(() => _passwordError = null),
            ),
            const SizedBox(height: WoussonSpacing.md),
            Wrap(
              spacing: WoussonSpacing.sm,
              runSpacing: WoussonSpacing.sm,
              children: <Widget>[
                WoussonButton.primary(
                  label: l.delConfirm,
                  loading: _busy,
                  onPressed: _busy || _password.text.isEmpty ? null : _request,
                ),
                WoussonButton.secondary(
                  label: l.cancel,
                  onPressed: _busy
                      ? null
                      : () => setState(() {
                          _asking = false;
                          _passwordError = null;
                          _password.clear();
                        }),
                ),
              ],
            ),
          ],
        ],
        if (_error != null) ...<Widget>[
          const SizedBox(height: WoussonSpacing.md),
          WoussonNotification.error(
            message: _error!,
            onDismiss: () => setState(() => _error = null),
          ),
        ],
      ],
    );
  }
}
