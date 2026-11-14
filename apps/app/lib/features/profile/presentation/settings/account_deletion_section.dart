import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/providers.dart';
import '../../../../app/theme/wousson_colors.dart';
import '../../../../app/theme/wousson_theme.dart';
import '../../../../core/i18n/l10n.dart';
import '../../../../core/permissions/permissions.dart';
import '../../../../shared/widgets/wousson_button.dart';
import '../../../../shared/widgets/wousson_notification.dart';
import '../../../../shared/widgets/wousson_text_field.dart';
import '../../domain/deletion_request.dart';
import 'settings_shared.dart';

/// Fermer son propre compte (ADR-039).
///
/// IMMEDIAT, ET SANS RETOUR : l'ecran le dit avant le geste, avec ce qui
/// reste. Le nom demeure sur les saisies deja faites ; tout le reste part.
///
/// LE DERNIER RESPONSABLE EST REFUSE PAR LE SERVEUR, qui dit quoi faire a
/// la place. L'ecran ne devine pas qui est le dernier.
class AccountDeletionSection extends ConsumerStatefulWidget {
  const AccountDeletionSection({super.key});

  @override
  ConsumerState<AccountDeletionSection> createState() =>
      _AccountDeletionSectionState();
}

class _AccountDeletionSectionState
    extends ConsumerState<AccountDeletionSection> {
  final TextEditingController _password = TextEditingController();

  bool _asking = false;
  bool _busy = false;
  String? _error;
  String? _passwordError;

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  Future<void> _delete() async {
    setState(() {
      _busy = true;
      _error = null;
      _passwordError = null;
    });

    final result = await ref
        .read(accountDeletionRepositoryProvider)
        .deleteOwnAccount(_password.text);
    if (!mounted) return;

    switch (result) {
      case AccountDeleted():
        // Le serveur a deja ferme toutes les sessions : la deconnexion
        // locale ne peut qu'echouer a le lui redire, et ce n'est pas une
        // erreur a montrer.
        try {
          await ref.read(authRepositoryProvider).signOut();
        } on Object catch (_) {}
        if (!mounted) return;
        setState(() {
          _busy = false;
          _asking = false;
        });
      case AccountDeletionPasswordRefused():
        setState(() {
          _busy = false;
          _passwordError = context.l10n.delPasswordWrong;
        });
      case AccountDeletionUnavailable(:final reason):
        setState(() {
          _busy = false;
          _error = reason;
        });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!ref.watch(accessProvider).can(Permissions.profileDelete)) {
      return const SizedBox.shrink();
    }

    final l = context.l10n;
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        const SizedBox(height: WoussonSpacing.xl),
        const Divider(),
        const SizedBox(height: WoussonSpacing.lg),
        PanelSection(label: l.accDeleteTitle),
        Text(l.accDeleteExplain, style: theme.textTheme.bodyMedium),
        const SizedBox(height: WoussonSpacing.md),
        if (!_asking)
          WoussonButton.secondary(
            label: l.accDeleteAction,
            onPressed: () => setState(() => _asking = true),
          )
        else ...<Widget>[
          Text(
            l.accDeletePasswordPrompt,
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
                label: l.accDeleteConfirm,
                loading: _busy,
                onPressed: _busy || _password.text.isEmpty ? null : _delete,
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
