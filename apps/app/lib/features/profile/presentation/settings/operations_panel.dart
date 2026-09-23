import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/providers.dart';
import '../../../../app/theme/wousson_colors.dart';
import '../../../../app/theme/wousson_theme.dart';
import '../../../../core/errors/user_message.dart';
import '../../../../core/i18n/l10n.dart';
import '../../../../core/permissions/permissions.dart';
import '../../../../shared/widgets/wousson_button.dart';
import '../../../../shared/widgets/wousson_notification.dart';
import 'settings_shared.dart';

/// Comment l'organisation travaille.
///
/// UNE DECISION D'EXPLOITATION, pas une constante de produit. Un marche
/// paye a huit jours, un grossiste a soixante : aucune valeur ne convient
/// aux deux, et le responsable est le seul a savoir laquelle est la
/// sienne.
///
/// LA FENETRE DE SAISIE ETAIT ICI, et n'y est plus : la saisie remonte
/// desormais sans limite (ADR-015). Il ne restait a regler qu'un obstacle
/// a la reprise d'un cahier.
///
/// LES BORNES SONT CELLES DU SERVEUR. Elles sont repetees ici pour que le
/// curseur ne propose pas ce qui sera refuse, pas pour valider : c'est
/// la contrainte de colonne qui refuse, et elle refuserait aussi un appel
/// direct.
class OperationsPanel extends ConsumerStatefulWidget {
  const OperationsPanel({super.key});

  @override
  ConsumerState<OperationsPanel> createState() => _OperationsPanelState();
}

class _OperationsPanelState extends ConsumerState<OperationsPanel> {
  static const int _dueMin = 1;
  static const int _dueMax = 365;

  int? _due;

  /// L'organisation deja chargee dans le curseur. Sans elle, un
  /// rechargement du contexte ecraserait un reglage en cours de choix.
  String? _loadedFor;

  bool _saving = false;
  String? _error;
  bool _saved = false;

  @override
  Widget build(BuildContext context) {
    final userContext = ref.watch(userContextProvider).value;

    if (userContext?.organizationId != null &&
        _loadedFor != userContext!.organizationId) {
      _loadedFor = userContext.organizationId;
      _due = userContext.receivableDueDays;
    }

    final due = _due ?? 30;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        PanelHeader(title: context.l10n.opsTitle),

        if (ref
            .watch(accessProvider)
            .can(Permissions.usersSelfOperate)) ...<Widget>[
          const _SelfOperatesSection(),
          const SizedBox(height: WoussonSpacing.xl),
        ],

        PanelSection(label: context.l10n.opsLateDelay),
        _DaySlider(
          value: due,
          minimum: _dueMin,
          maximum: _dueMax,
          enabled: !_saving,
          summary: _months(due),
          onChanged: (value) => setState(() {
            _due = value;
            _saved = false;
          }),
        ),

        if (_error != null) ...<Widget>[
          const SizedBox(height: WoussonSpacing.lg),
          WoussonNotification.error(
            message: _error!,
            onDismiss: () => setState(() => _error = null),
          ),
        ],
        if (_saved) ...<Widget>[
          const SizedBox(height: WoussonSpacing.lg),
          WoussonNotification(
            tone: WoussonNotificationTone.success,
            message: context.l10n.opsSaved,
          ),
        ],

        const SizedBox(height: WoussonSpacing.lg),
        WoussonButton.primary(
          label: context.l10n.commonSaveChanges,
          loading: _saving,
          onPressed: _saving ? null : _save,
        ),
      ],
    );
  }

  /// Un nombre de jours parle mal ; sa duree parle.
  String _months(int days) {
    final l10n = context.l10n;
    if (days < 31) return l10n.opsDays(days);

    if (days < 365) {
      final months = (days / 30.4).round();
      return months == 1
          ? l10n.opsDaysAboutOneMonth(days)
          : l10n.opsDaysAboutMonths(days, months);
    }

    return l10n.opsDaysAboutOneYear(days);
  }

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _error = null;
      _saved = false;
    });

    try {
      await ref
          .read(operationalSettingsRepositoryProvider)
          .save(receivableDueDays: _due);

      // LE CONTEXTE PORTE CETTE VALEUR : sans cette relecture, la liste
      // des creances garderait l'ancien delai jusqu'au prochain
      // demarrage.
      ref.invalidate(userContextProvider);

      if (!mounted) return;
      setState(() {
        _saving = false;
        _saved = true;
      });
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = describeFailure(
          error,
          action: context.l10n.commonSaveFailedAction,
        ).message;
      });
    }
  }
}

/// Le responsable declare saisir lui-meme (ADR-024).
///
/// ENREGISTRE AU BASCULEMENT, sans bouton : c'est un choix sur sa propre
/// facon de travailler, qui change aussitot ses onglets. La valeur
/// affichee est celle du serveur ; en cas d'echec, l'interrupteur revient
/// ou il etait et l'erreur le dit.
class _SelfOperatesSection extends ConsumerStatefulWidget {
  const _SelfOperatesSection();

  @override
  ConsumerState<_SelfOperatesSection> createState() =>
      _SelfOperatesSectionState();
}

class _SelfOperatesSectionState extends ConsumerState<_SelfOperatesSection> {
  bool _saving = false;
  String? _error;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final enabled = ref.watch(userContextProvider).value?.alsoOperates ?? false;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        PanelSection(label: context.l10n.opsFieldEntrySection),
        SwitchListTile.adaptive(
          contentPadding: EdgeInsets.zero,
          value: enabled,
          onChanged: _saving ? null : _toggle,
          title: Text(
            context.l10n.opsFieldEntryTitle,
            style: theme.textTheme.bodyLarge,
          ),
          subtitle: Text(
            context.l10n.opsFieldEntryHint,
            style: theme.textTheme.bodySmall?.copyWith(
              color: WoussonColors.blueLight,
            ),
          ),
        ),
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

  Future<void> _toggle(bool value) async {
    setState(() {
      _saving = true;
      _error = null;
    });

    try {
      await ref.read(profileRepositoryProvider).setSelfOperates(enabled: value);

      // Le contexte porte le drapeau, et les onglets en dependent.
      ref.invalidate(userContextProvider);
      if (mounted) setState(() => _saving = false);
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = describeFailure(
          error,
          action: context.l10n.commonSaveFailedAction,
        ).message;
      });
    }
  }
}

/// Un nombre de jours, choisi au doigt.
///
/// UN CURSEUR ET NON UN CLAVIER. Ce reglage se choisit par ordre de
/// grandeur, « environ un mois », pas au jour pres. Un champ de texte
/// aurait demande un clavier numerique et une validation, pour une
/// precision dont personne n'a besoin.
class _DaySlider extends StatelessWidget {
  const _DaySlider({
    required this.value,
    required this.minimum,
    required this.maximum,
    required this.enabled,
    required this.summary,
    required this.onChanged,
  });

  final int value;
  final int minimum;
  final int maximum;
  final bool enabled;
  final String summary;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          summary,
          style: theme.textTheme.bodyLarge?.copyWith(
            color: WoussonColors.bluePrimary,
          ),
        ),
        Slider(
          value: value.clamp(minimum, maximum).toDouble(),
          min: minimum.toDouble(),
          max: maximum.toDouble(),
          onChanged: enabled ? (v) => onChanged(v.round()) : null,
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: <Widget>[
            Text(
              context.l10n.opsDaysShort(minimum),
              style: theme.textTheme.bodySmall?.copyWith(
                color: WoussonColors.blueLight,
              ),
            ),
            Text(
              context.l10n.opsDaysShort(maximum),
              style: theme.textTheme.bodySmall?.copyWith(
                color: WoussonColors.blueLight,
              ),
            ),
          ],
        ),
      ],
    );
  }
}
