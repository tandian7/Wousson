import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/wousson_colors.dart';
import '../../../app/theme/wousson_theme.dart';
import '../../../core/errors/user_message.dart';
import '../../../core/i18n/l10n.dart';
import '../../../shared/widgets/wousson_button.dart';
import '../../../shared/widgets/wousson_notification.dart';
import '../../../shared/widgets/wousson_text_field.dart';
import 'organizations_screen.dart'
    show platformOrganizationsProvider, platformRepositoryProvider;

/// Ce qu'on supprime.
enum PermanentTarget {
  farm,
  organization;

  /// « Recopiez le nom de la ferme… » : une phrase entiere par cible, la
  /// grammaire ne se recompose pas d une langue a l autre.
  String retypeIn(AppLocalizations l) => switch (this) {
    PermanentTarget.farm => l.platRetypeFarmName,
    PermanentTarget.organization => l.platRetypeOrgName,
  };
}

/// Suppression definitive, reservee a l'equipe Wousson.
///
/// LE NOM SE RECOPIE A LA MAIN. Une case a cocher se coche sans lire ; un
/// nom se tape, et le taper oblige a regarder lequel. Le serveur exige la
/// meme correspondance : l'ecran ne fait pas office de garde-fou, il le
/// double.
///
/// CE N'EST PAS UNE FERMETURE. Fermer une ferme la retire du travail
/// quotidien et garde son histoire. Ici tout part : collectes, ventes,
/// depenses, mouvements de stock, mouvements de cheptel. Le texte le dit
/// avec ces mots-la, pas avec « etes-vous sur ».
class PermanentDeleteSheet extends ConsumerStatefulWidget {
  const PermanentDeleteSheet({
    required this.target,
    required this.id,
    required this.name,
    this.subtitle,
    super.key,
  });

  final PermanentTarget target;
  final String id;

  /// Le nom exact a recopier.
  final String name;

  /// Ce que la suppression emporte, quand on peut le chiffrer.
  final String? subtitle;

  @override
  ConsumerState<PermanentDeleteSheet> createState() =>
      _PermanentDeleteSheetState();
}

class _PermanentDeleteSheetState extends ConsumerState<PermanentDeleteSheet> {
  final _confirm = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _confirm.dispose();
    super.dispose();
  }

  bool get _matches => _confirm.text.trim() == widget.name.trim();

  Future<void> _delete() async {
    setState(() {
      _busy = true;
      _error = null;
    });

    final repository = ref.read(platformRepositoryProvider);

    try {
      switch (widget.target) {
        case PermanentTarget.farm:
          await repository.deleteFarm(
            farmId: widget.id,
            confirmName: _confirm.text,
          );
        case PermanentTarget.organization:
          await repository.deleteOrganization(
            organizationId: widget.id,
            confirmName: _confirm.text,
          );
      }

      ref.invalidate(platformOrganizationsProvider);
      if (mounted) Navigator.of(context).pop(true);
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = describeFailure(
          error,
          action: context.l10n.platDeleteFailedAction,
        ).message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Padding(
      padding: EdgeInsets.only(
        left: WoussonSpacing.lg,
        right: WoussonSpacing.lg,
        top: WoussonSpacing.lg,
        bottom: MediaQuery.viewInsetsOf(context).bottom + WoussonSpacing.lg,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            context.l10n.platDeleteForever,
            style: theme.textTheme.titleMedium,
          ),
          const SizedBox(height: WoussonSpacing.md),

          WoussonNotification(
            tone: WoussonNotificationTone.error,
            title: widget.name,
            message: widget.target == PermanentTarget.farm
                ? context.l10n.platDeleteFarmWarning
                : context.l10n.platDeleteOrgWarning,
          ),

          if (widget.subtitle != null) ...<Widget>[
            const SizedBox(height: WoussonSpacing.sm),
            Text(
              widget.subtitle!,
              style: theme.textTheme.bodySmall?.copyWith(
                color: WoussonColors.textMuted,
              ),
            ),
          ],

          const SizedBox(height: WoussonSpacing.lg),
          Text(
            widget.target.retypeIn(context.l10n),
            style: theme.textTheme.bodyMedium,
          ),
          const SizedBox(height: WoussonSpacing.sm),
          WoussonTextField(
            controller: _confirm,
            label: context.l10n.platExactName,
            enabled: !_busy,
            onChanged: (_) => setState(() {}),
          ),

          if (_error != null) ...<Widget>[
            const SizedBox(height: WoussonSpacing.md),
            WoussonNotification.error(message: _error!),
          ],

          const SizedBox(height: WoussonSpacing.lg),
          WoussonButton.action(
            label: context.l10n.platDeleteForever,
            icon: Icons.delete_forever_outlined,
            expanded: true,
            loading: _busy,
            onPressed: _matches && !_busy ? _delete : null,
          ),
          const SizedBox(height: WoussonSpacing.sm),
          WoussonButton.secondary(
            label: context.l10n.cancel,
            expanded: true,
            onPressed: _busy ? null : () => Navigator.of(context).pop(false),
          ),
        ],
      ),
    );
  }
}
