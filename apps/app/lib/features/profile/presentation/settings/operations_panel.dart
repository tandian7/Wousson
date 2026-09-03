import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/providers.dart';
import '../../../../app/theme/wousson_colors.dart';
import '../../../../app/theme/wousson_theme.dart';
import '../../../../core/errors/user_message.dart';
import '../../../../shared/widgets/wousson_button.dart';
import '../../../../shared/widgets/wousson_notification.dart';
import 'settings_shared.dart';

/// Comment l'organisation travaille.
///
/// DEUX DECISIONS D'EXPLOITATION, pas deux constantes de produit. Une
/// ferme qui arrive avec un an de cahier n'a pas le meme besoin qu'une
/// ferme en regime de croisiere, ou une fenetre large devient une
/// invitation a saisir de memoire. Un marche paye a huit jours, un
/// grossiste a soixante.
///
/// LES BORNES SONT CELLES DU SERVEUR. Elles sont repetees ici pour que le
/// curseur ne propose pas ce qui sera refuse -- pas pour valider : c'est
/// la contrainte de colonne qui refuse, et elle refuserait aussi un appel
/// direct.
class OperationsPanel extends ConsumerStatefulWidget {
  const OperationsPanel({super.key});

  @override
  ConsumerState<OperationsPanel> createState() => _OperationsPanelState();
}

class _OperationsPanelState extends ConsumerState<OperationsPanel> {
  static const int _backfillMin = 7;
  static const int _backfillMax = 3650;

  /// Les fenetres qu'on choisit vraiment : une semaine, un mois, un
  /// trimestre... jusqu'a dix ans. Entre deux paliers, l'ecart n'a jamais
  /// change une decision d'exploitation.
  static const List<int> _backfillSteps = <int>[
    7,
    14,
    30,
    60,
    92,
    183,
    365,
    730,
    1095,
    1825,
    3650,
  ];
  static const int _dueMin = 1;
  static const int _dueMax = 365;

  int? _backfill;
  int? _due;

  /// L'organisation deja chargee dans les curseurs. Sans elle, un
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
      _backfill = userContext.backfillDays;
      _due = userContext.receivableDueDays;
    }

    final backfill = _backfill ?? 92;
    final due = _due ?? 30;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        const PanelHeader(title: 'Exploitation'),

        const PanelSection(label: 'Fenetre de saisie'),
        _DaySlider(
          value: backfill,
          minimum: _backfillMin,
          maximum: _backfillMax,
          steps: _backfillSteps,
          enabled: !_saving,
          summary: _months(backfill),
          onChanged: (value) => setState(() {
            _backfill = value;
            _saved = false;
          }),
        ),

        const SizedBox(height: WoussonSpacing.xl),
        const PanelSection(label: 'Delai avant retard'),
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
          const WoussonNotification(
            tone: WoussonNotificationTone.success,
            message: 'Les reglages sont enregistres.',
          ),
        ],

        const SizedBox(height: WoussonSpacing.lg),
        WoussonButton.primary(
          label: 'Enregistrer les modifications',
          loading: _saving,
          onPressed: _saving ? null : _save,
        ),
      ],
    );
  }

  /// Un nombre de jours parle mal ; sa duree parle.
  ///
  /// AU-DELA D'UN AN, ON COMPTE EN ANNEES. La fenetre monte a dix ans, et
  /// « 3650 jours, environ 120 mois » ne dit plus rien a personne.
  String _months(int days) {
    if (days < 31) return '$days jours';

    if (days < 365) {
      final months = (days / 30.4).round();
      return '$days jours, environ ${months == 1 ? 'un mois' : '$months mois'}';
    }

    final years = (days / 365.25).round();
    return '$days jours, environ ${years == 1 ? 'un an' : '$years ans'}';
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
          .save(backfillDays: _backfill, receivableDueDays: _due);

      // LE CONTEXTE PORTE CES DEUX VALEURS : sans cette relecture, la
      // feuille de collecte garderait l'ancienne fenetre jusqu'au
      // prochain demarrage.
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
          action: 'L enregistrement a echoue.',
        ).message;
      });
    }
  }
}

/// Un nombre de jours, choisi au doigt.
///
/// UN CURSEUR ET NON UN CLAVIER. Ces deux reglages se choisissent par
/// ordre de grandeur -- « environ trois mois » -- pas au jour pres. Un
/// champ de texte aurait demande un clavier numerique et une validation,
/// pour une precision dont personne n'a besoin.
class _DaySlider extends StatelessWidget {
  const _DaySlider({
    required this.value,
    required this.minimum,
    required this.maximum,
    required this.enabled,
    required this.summary,
    required this.onChanged,
    this.steps,
  });

  final int value;
  final int minimum;
  final int maximum;
  final bool enabled;
  final String summary;
  final ValueChanged<int> onChanged;

  /// Paliers proposes, quand l'etendue est trop large pour un curseur
  /// continu.
  ///
  /// DIX ANS SUR TROIS CENTS PIXELS, c'est douze jours par pixel : viser
  /// « trois mois » devient impossible. Une valeur hors paliers -- reglee
  /// par l'API -- reste affichee telle quelle ; seule la poignee s'aligne
  /// sur le palier le plus proche.
  final List<int>? steps;

  int get _nearestStep {
    var best = 0;
    for (var i = 1; i < steps!.length; i++) {
      if ((steps![i] - value).abs() < (steps![best] - value).abs()) best = i;
    }
    return best;
  }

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
        if (steps == null)
          Slider(
            value: value.clamp(minimum, maximum).toDouble(),
            min: minimum.toDouble(),
            max: maximum.toDouble(),
            onChanged: enabled ? (v) => onChanged(v.round()) : null,
          )
        else
          Slider(
            value: _nearestStep.toDouble(),
            max: (steps!.length - 1).toDouble(),
            divisions: steps!.length - 1,
            onChanged: enabled ? (v) => onChanged(steps![v.round()]) : null,
          ),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: <Widget>[
            Text(
              '$minimum j',
              style: theme.textTheme.bodySmall?.copyWith(
                color: WoussonColors.blueLight,
              ),
            ),
            Text(
              '$maximum j',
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
