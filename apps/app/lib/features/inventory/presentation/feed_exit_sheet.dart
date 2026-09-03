import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../app/theme/wousson_colors.dart';
import '../../../app/theme/wousson_theme.dart';
import '../../../core/errors/user_message.dart';
import '../../../shared/widgets/wousson_button.dart';
import '../../../shared/widgets/wousson_counter.dart';
import '../../../shared/widgets/wousson_date_field.dart';
import '../../../shared/widgets/wousson_notification.dart';
import '../../livestock/domain/livestock_event.dart' show productionDay;
import '../domain/inventory.dart';
import 'inventory_providers.dart';

/// Nouvelle sortie d'aliment.
///
/// C'EST UNE SORTIE, JAMAIS UNE ENTREE. L'agent distribue l'aliment aux
/// poules ; l'acheter et le receptionner sont des gestes de gestionnaire.
/// Il n'y a donc aucun choix de sens a faire : PostgreSQL n'autorise a
/// l'agent que `consumption` et `loss`, et cette feuille n'ecrit que
/// `consumption`.
///
/// LE TYPE D'ALIMENT EST OBLIGATOIRE, meme s'il n'y en a qu'un. Preselec-
/// tionner le premier article ferait sortir du mauvais le jour ou la ferme
/// en tient deux -- ponte et demarrage -- sans que rien ne le signale, et
/// deux stocks seraient faux en meme temps.
///
/// LE STOCK SUIT LE CHOIX. Il s'affiche des qu'un aliment est selectionne,
/// avant la saisie de la quantite : l'agent doit savoir ce qu'il reste
/// avant de decider ce qu'il sort, pas apres.
///
/// UN COMPTEUR, PAS UN CLAVIER. `docs/roles-access.md` : l'agent saisit
/// debout, parfois avec des gants. Le gestionnaire, lui, a `MovementSheet`
/// et son champ de texte -- il est assis, et saisit des decimales.
///
/// EXIGE LE RESEAU (ADR-008). Le bouton attend la reponse de PostgreSQL.
/// Ce qu'il confirme est acquis, jamais « en attente d'envoi ».
class FeedExitSheet extends ConsumerStatefulWidget {
  const FeedExitSheet({required this.farmId, required this.lines, super.key});

  final String farmId;

  /// Articles d'aliment de la ferme, avec leur niveau courant.
  final List<StockLine> lines;

  @override
  ConsumerState<FeedExitSheet> createState() => _FeedExitSheetState();
}

class _FeedExitSheetState extends ConsumerState<FeedExitSheet> {
  String? _itemId;
  int _quantity = 0;

  /// Le jour de la distribution, pas celui de la saisie.
  ///
  /// LA CONSOMMATION SE COMPTE PAR JOUR. Reporter au jour de la saisie
  /// l'aliment distribue mardi fausse deux journees : celle de mardi, qui
  /// parait n'avoir rien consomme, et celle du report, qui parait en avoir
  /// consomme le double.
  DateTime _occurredOn = productionDay(DateTime.now());

  bool _submitting = false;
  String? _error;

  StockLine? get _selected =>
      widget.lines.where((line) => line.item.id == _itemId).firstOrNull;

  Future<void> _submit() async {
    final line = _selected;
    if (line == null) return;

    final organizationId = ref.read(userContextProvider).value?.organizationId;
    if (organizationId == null) {
      setState(() => _error = 'Votre organisation n a pas pu etre determinee.');
      return;
    }

    setState(() {
      _submitting = true;
      _error = null;
    });

    try {
      await ref
          .read(inventoryRepositoryProvider)
          .recordMovement(
            organizationId: organizationId,
            farmId: widget.farmId,
            itemId: line.item.id,
            type: InventoryMovementType.consumption,
            quantity: _quantity.toDouble(),
            occurredOn: _occurredOn,
          );

      // Le stock ET l'historique sont relus. `feedMovementsProvider` depend
      // de `feedStockProvider`, mais on invalide les deux explicitement :
      // l'ecran d'appel doit montrer le nouveau niveau et la nouvelle ligne
      // sans que l'agent ait a tirer vers le bas.
      ref
        ..invalidate(feedStockProvider(widget.farmId))
        ..invalidate(stockProvider(widget.farmId))
        ..invalidate(movementsProvider(widget.farmId))
        ..invalidate(feedMovementsProvider(widget.farmId));

      if (!mounted) return;
      Navigator.of(context).pop(
        'Sortie de $_quantity ${line.item.unit} de ${line.item.name} '
        'enregistree.',
      );
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _error = describeFailure(
          error,
          action: 'La sortie n a pas pu etre enregistree.',
        ).message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final selected = _selected;
    final remaining = selected?.quantity;

    return Padding(
      padding: EdgeInsets.only(
        left: WoussonSpacing.lg,
        right: WoussonSpacing.lg,
        top: WoussonSpacing.lg,
        bottom: MediaQuery.of(context).viewInsets.bottom + WoussonSpacing.lg,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text('Nouvelle sortie', style: theme.textTheme.titleMedium),
            const SizedBox(height: WoussonSpacing.lg),

            DropdownButtonFormField<String>(
              initialValue: _itemId,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'Type d aliment',
                border: OutlineInputBorder(),
              ),
              hint: const Text('Choisir l aliment'),
              items: <DropdownMenuItem<String>>[
                for (final line in widget.lines)
                  DropdownMenuItem<String>(
                    value: line.item.id,
                    child: Text(
                      line.item.name,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
              onChanged: _submitting
                  ? null
                  : (value) => setState(() {
                      _itemId = value;
                      // La quantite repart de zero : un nombre saisi pour
                      // un aliment n'a aucun sens pour un autre, et pourrait
                      // depasser son stock.
                      _quantity = 0;
                    }),
            ),
            const SizedBox(height: WoussonSpacing.lg),

            _AvailableStock(line: selected),
            const SizedBox(height: WoussonSpacing.lg),

            WoussonDateField(
              label: 'Jour de la sortie',
              value: _occurredOn,
              enabled: !_submitting,
              earliest: backfillEarliestDay(
                ref.watch(userContextProvider).value?.collectionBackfillDays ??
                    92,
              ),
              onPicked: (day) => setState(() => _occurredOn = day),
            ),
            const SizedBox(height: WoussonSpacing.lg),

            WoussonCounter(
              label: selected == null
                  ? 'Quantite sortie'
                  : 'Quantite sortie (${selected.item.unit})',
              value: _quantity,
              // Le pas de 1 conviendrait a des sacs, pas a des kilos. Dix
              // est le compromis : un sac pese 25 ou 50 kg, et atteindre 50
              // par pas de 1 demanderait cinquante appuis.
              step: 10,
              // On ne sort pas plus qu'il n'y a : le stock deviendrait
              // negatif, ce qui n'a aucun sens et fausserait l'autonomie de
              // toute la ferme.
              //
              // Stock INCONNU : on ne plafonne pas. Bloquer la saisie parce
              // qu'une lecture a echoue empecherait l'agent de travailler
              // pour une raison qui ne le concerne pas.
              maximum: remaining == null ? 9999 : remaining.floor(),
              enabled: !_submitting && selected != null,
              onChanged: (value) => setState(() => _quantity = value),
            ),

            if (_error != null) ...<Widget>[
              const SizedBox(height: WoussonSpacing.md),
              WoussonNotification.error(
                message: _error!,
                onDismiss: () => setState(() => _error = null),
              ),
            ],

            const SizedBox(height: WoussonSpacing.xl),
            WoussonButton.action(
              label: 'Enregistrer',
              icon: Icons.check,
              expanded: true,
              loading: _submitting,
              onPressed: _submitting || selected == null || _quantity == 0
                  ? null
                  : _submit,
            ),
          ],
        ),
      ),
    );
  }
}

/// Stock de l'aliment choisi, affiche avant la saisie.
class _AvailableStock extends StatelessWidget {
  const _AvailableStock({required this.line});

  final StockLine? line;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final current = line;

    if (current == null) {
      return Text(
        'Choisissez l aliment pour voir le stock disponible.',
        style: theme.textTheme.bodySmall?.copyWith(
          color: WoussonColors.blueLight,
        ),
      );
    }

    final quantity = current.quantity;
    final low = current.isBelowThreshold ?? false;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(
          'STOCK DISPONIBLE',
          style: theme.textTheme.labelSmall?.copyWith(
            color: WoussonColors.blueLight,
            letterSpacing: 0.8,
          ),
        ),
        const SizedBox(height: WoussonSpacing.xs),
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: <Widget>[
            Text(
              // Un stock pas encore lu n'est pas un stock vide. « 0 »
              // ferait croire a une rupture.
              quantity == null ? '—' : quantity.toStringAsFixed(0),
              style: theme.textTheme.headlineMedium?.copyWith(
                color: low
                    ? WoussonColors.redAccent
                    : WoussonColors.bluePrimary,
              ),
            ),
            const SizedBox(width: WoussonSpacing.sm),
            Padding(
              padding: const EdgeInsets.only(bottom: WoussonSpacing.xs),
              child: Text(
                current.item.unit,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: WoussonColors.blueLight,
                ),
              ),
            ),
          ],
        ),
        if (low) ...<Widget>[
          const SizedBox(height: WoussonSpacing.xs),
          Text(
            'Sous le seuil d alerte.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: WoussonColors.redAccent,
            ),
          ),
        ],
      ],
    );
  }
}
