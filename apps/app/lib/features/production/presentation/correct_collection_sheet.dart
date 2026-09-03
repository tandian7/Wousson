import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../app/theme/wousson_colors.dart';
import '../../../app/theme/wousson_theme.dart';
import '../../../core/errors/user_message.dart';
import '../../../shared/widgets/wousson_button.dart';
import '../../../shared/widgets/wousson_counter.dart';
import '../../../shared/widgets/wousson_notification.dart';
import '../domain/egg_collection.dart';
import 'collection_providers.dart';

/// Correction d'une collecte deja enregistree.
///
/// LES COMPTEURS PARTENT DE LA VALEUR SAISIE, pas de zero. L'agent corrige
/// une erreur de comptage -- 14 alveoles au lieu de 15 -- il ne resaisit pas
/// sa journee. Repartir de zero l'obligerait a tout recompter de tete et
/// produirait une seconde erreur pour en corriger une premiere.
///
/// AUCUN BOUTON DE SUPPRESSION, et ce n'est pas un oubli. Une collecte ne
/// s'efface pas : `egg_collections` n'a aucune policy `delete`, et un jour
/// de production qui disparaitrait laisserait un trou dans le taux de ponte
/// que personne ne saurait expliquer six mois plus tard.
class CorrectCollectionSheet extends ConsumerStatefulWidget {
  const CorrectCollectionSheet({
    required this.collection,
    required this.farmId,
    super.key,
  });

  final EggCollection collection;
  final String farmId;

  @override
  ConsumerState<CorrectCollectionSheet> createState() =>
      _CorrectCollectionSheetState();
}

class _CorrectCollectionSheetState
    extends ConsumerState<CorrectCollectionSheet> {
  late int _trays = widget.collection.trays;
  late int _units = widget.collection.units;
  late int _broken = widget.collection.broken;
  late int _dirty = widget.collection.dirty;

  bool _submitting = false;
  String? _error;

  int get _total => _trays * 30 + _units;

  bool get _changed =>
      _trays != widget.collection.trays ||
      _units != widget.collection.units ||
      _broken != widget.collection.broken ||
      _dirty != widget.collection.dirty;

  Future<void> _submit() async {
    setState(() {
      _submitting = true;
      _error = null;
    });

    try {
      await ref
          .read(collectionsRepositoryProvider)
          .correct(
            widget.collection,
            trays: _trays,
            units: _units,
            broken: _broken,
            dirty: _dirty,
          );

      ref
        ..invalidate(recentCollectionsProvider(widget.farmId))
        ..invalidate(todayCollectionProvider(widget.farmId));

      if (!mounted) return;
      Navigator.of(context).pop();
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _error = describeFailure(
          error,
          action: 'La correction n a pas pu etre enregistree.',
        ).message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final date = widget.collection.collectionDate;

    return Padding(
      padding: EdgeInsets.only(
        left: WoussonSpacing.lg,
        right: WoussonSpacing.lg,
        top: WoussonSpacing.lg,
        bottom: MediaQuery.viewInsetsOf(context).bottom + WoussonSpacing.lg,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(
              'Corriger la collecte du '
              '${date.day.toString().padLeft(2, '0')}/'
              '${date.month.toString().padLeft(2, '0')}',
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: WoussonSpacing.xs),
            Text(
              'Saisie a ${widget.collection.totalEggs} oeufs. Ajustez ce qui '
              'ne correspond pas ; la saisie n est jamais supprimee.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: WoussonColors.blueLight,
              ),
            ),
            const SizedBox(height: WoussonSpacing.lg),

            WoussonCounter(
              label: 'Alveoles de 30 oeufs',
              value: _trays,
              enabled: !_submitting,
              onChanged: (v) => setState(() => _trays = v),
            ),
            const SizedBox(height: WoussonSpacing.lg),
            WoussonCounter(
              label: 'Oeufs a l unite',
              value: _units,
              maximum: 29,
              enabled: !_submitting,
              onChanged: (v) => setState(() => _units = v),
            ),
            const SizedBox(height: WoussonSpacing.lg),

            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Expanded(
                  child: WoussonCounter(
                    label: 'Casses',
                    value: _broken,
                    size: WoussonCounterSize.compact,
                    maximum: _total,
                    enabled: !_submitting,
                    onChanged: (v) => setState(() => _broken = v),
                  ),
                ),
                const SizedBox(width: WoussonSpacing.md),
                Expanded(
                  child: WoussonCounter(
                    label: 'Sales',
                    value: _dirty,
                    size: WoussonCounterSize.compact,
                    maximum: _total - _broken,
                    enabled: !_submitting,
                    onChanged: (v) => setState(() => _dirty = v),
                  ),
                ),
              ],
            ),

            const SizedBox(height: WoussonSpacing.md),
            Text(
              'Nouveau total : $_total oeufs',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: WoussonColors.bluePrimary,
              ),
            ),

            if (_error != null) ...<Widget>[
              const SizedBox(height: WoussonSpacing.md),
              WoussonNotification.error(
                message: _error!,
                onDismiss: () => setState(() => _error = null),
              ),
            ],

            const SizedBox(height: WoussonSpacing.xl),
            WoussonButton.primary(
              label: 'Enregistrer la correction',
              expanded: true,
              loading: _submitting,
              // Inerte tant que rien n'a bouge : reecrire les memes chiffres
              // n'est pas une correction, et l'ecriture porterait un
              // horodatage qui laisserait croire a une reprise.
              onPressed: _submitting || !_changed || _total == 0
                  ? null
                  : _submit,
            ),
          ],
        ),
      ),
    );
  }
}
