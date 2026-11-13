import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/providers.dart';
import '../../../../app/theme/wousson_colors.dart';
import '../../../../app/theme/wousson_theme.dart';
import '../../../../core/errors/user_message.dart';
import '../../../../core/i18n/l10n.dart';
import '../../../../core/money/currency.dart';
import '../../../../shared/widgets/wousson_button.dart';
import '../../../../shared/widgets/wousson_loader.dart';
import '../../../../shared/widgets/wousson_notification.dart';
import 'deletion_section.dart';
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
///
/// LA DEVISE SE CHOISIT TANT QUE RIEN N'EST CHIFFRE (ADR-033). Ensuite le
/// choix s'eteint et dit pourquoi : le serveur refuserait de toute facon.
class OperationsPanel extends ConsumerStatefulWidget {
  const OperationsPanel({super.key});

  @override
  ConsumerState<OperationsPanel> createState() => _OperationsPanelState();
}

class _OperationsPanelState extends ConsumerState<OperationsPanel> {
  static const int _dueMin = 1;
  static const int _dueMax = 365;

  int? _due;
  String? _currency;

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
      _currency = userContext.organizationCurrency;
    }

    final due = _due ?? 30;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        PanelHeader(title: context.l10n.opsTitle),

        PanelSection(label: context.l10n.opsCurrency),
        _CurrencyChoice(
          value: _currency,
          saved: userContext?.organizationCurrency,
          enabled: !_saving,
          onChanged: (value) => setState(() {
            _currency = value;
            _saved = false;
          }),
        ),
        const SizedBox(height: WoussonSpacing.lg),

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

        const DeletionSection(),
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
      final repository = ref.read(operationalSettingsRepositoryProvider);
      final currency = _currency;
      if (currency != null &&
          currency !=
              ref.read(userContextProvider).value?.organizationCurrency) {
        await repository.saveCurrency(currency);
      }
      await repository.save(receivableDueDays: _due);

      // LE CONTEXTE PORTE CES VALEURS : sans cette relecture, la liste
      // des creances garderait l'ancien delai, et chaque saisie
      // l'ancienne devise, jusqu'au prochain demarrage.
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
                color: WoussonColors.textMuted,
              ),
            ),
            Text(
              context.l10n.opsDaysShort(maximum),
              style: theme.textTheme.bodySmall?.copyWith(
                color: WoussonColors.textMuted,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// Les cinq devises. Eteintes des qu'un montant existe, ou tant qu'on ne
/// sait pas s'il en existe : proposer un choix que le serveur refusera
/// serait mentir.
class _CurrencyChoice extends ConsumerWidget {
  const _CurrencyChoice({
    required this.value,
    required this.saved,
    required this.enabled,
    required this.onChanged,
  });

  final String? value;

  /// La devise enregistree, celle que le message de verrou nomme.
  final String? saved;
  final bool enabled;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final muted = Theme.of(
      context,
    ).textTheme.bodySmall?.copyWith(color: WoussonColors.textMuted);
    final locked = ref.watch(currencyLockedProvider);
    final free = locked.value == false;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        RadioGroup<String>(
          groupValue: value,
          onChanged: (choice) {
            if (choice != null && free && enabled) onChanged(choice);
          },
          child: Column(
            children: <Widget>[
              for (final currency in Currency.values)
                RadioListTile<String>(
                  value: currency.code,
                  enabled: free && enabled,
                  contentPadding: EdgeInsets.zero,
                  title: Text(currency.labelIn(l)),
                ),
            ],
          ),
        ),
        locked.when(
          loading: () => const WoussonLoader.inline(),
          error: (_, _) => Text(
            l.opsCurrencyUnknown,
            style: muted?.copyWith(color: WoussonColors.redAccent),
          ),
          data: (isLocked) => isLocked
              ? Text(l.opsCurrencyLocked(saved ?? value ?? ''), style: muted)
              : const SizedBox.shrink(),
        ),
      ],
    );
  }
}
