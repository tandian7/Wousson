import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../app/theme/wousson_colors.dart';
import '../../../app/theme/wousson_theme.dart';
import '../../../shared/widgets/wousson_button.dart';
import '../../../shared/widgets/wousson_card.dart';
import '../../../shared/widgets/wousson_counter.dart';
import '../../../shared/widgets/wousson_empty_state.dart';
import '../../../shared/widgets/wousson_error_state.dart';
import '../../../shared/widgets/wousson_loader.dart';
import '../../../shared/widgets/wousson_notification.dart';
import '../../farms/presentation/current_farm_guard.dart';
import '../../livestock/presentation/livestock_providers.dart';
import '../domain/inventory.dart';
import 'inventory_providers.dart';

/// Sortie d'aliment : le geste quotidien de l'agent terrain.
///
/// C'EST UNE SORTIE, JAMAIS UNE ENTREE. L'agent distribue l'aliment aux
/// poules ; l'acheter et le receptionner sont des gestes de gestionnaire.
/// PostgreSQL le tient : `inventory_movements_insert` n'autorise a l'agent
/// que `consumption` et `loss`.
///
/// L'AUTONOMIE EST LE CHIFFRE UTILE. « 340 kg » n'apprend rien a personne ;
/// « onze jours » dit quand commander. Elle se calcule depuis la ration par
/// poule et l'effectif reel de la ferme -- deux valeurs que le serveur
/// connait deja.
class FeedScreen extends ConsumerStatefulWidget {
  const FeedScreen({super.key});

  @override
  ConsumerState<FeedScreen> createState() => _FeedScreenState();
}

class _FeedScreenState extends ConsumerState<FeedScreen> {
  String? _itemId;
  int _quantity = 0;
  bool _submitting = false;
  String? _error;
  String? _confirmation;

  Future<void> _submit(String farmId, StockLine line) async {
    final userContext = ref.read(userContextProvider).value;
    final organizationId = userContext?.organizationId;
    if (organizationId == null) {
      setState(() => _error = 'Votre organisation n a pas pu etre determinee.');
      return;
    }

    setState(() {
      _submitting = true;
      _error = null;
      _confirmation = null;
    });

    try {
      await ref
          .read(inventoryRepositoryProvider)
          .recordMovement(
            organizationId: organizationId,
            farmId: farmId,
            itemId: line.item.id,
            type: InventoryMovementType.consumption,
            quantity: _quantity.toDouble(),
            occurredOn: DateTime.now(),
          );

      ref
        ..invalidate(feedStockProvider(farmId))
        ..invalidate(stockProvider(farmId))
        ..invalidate(movementsProvider(farmId));

      if (!mounted) return;
      setState(() {
        _submitting = false;
        _confirmation = 'Sortie de $_quantity ${line.item.unit} enregistree.';
        _quantity = 0;
      });
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _error = 'La sortie n a pas pu etre enregistree. $error';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return CurrentFarmGuard(builder: (context, farmId) => _body(farmId));
  }

  Widget _body(String farmId) {
    final stock = ref.watch(feedStockProvider(farmId));
    final population = ref.watch(farmPopulationProvider(farmId)).value;

    return stock.when(
      loading: () => const WoussonLoader(message: 'Chargement du stock'),
      error: (error, _) => WoussonErrorState(
        title: 'Stock indisponible',
        description:
            'Le stock d aliment n a pas pu etre lu. Verifiez votre '
            'connexion, puis reessayez.',
        details: '$error',
        onRetry: () => ref.invalidate(feedStockProvider(farmId)),
      ),
      data: (lines) {
        if (lines.isEmpty) {
          return const WoussonEmptyState(
            icon: Icons.grain_outlined,
            title: 'Aucun aliment en stock',
            description:
                'Le gestionnaire n a pas encore declare d article d aliment. '
                'Il n y a donc rien a sortir.',
          );
        }

        // LE TYPE D'ALIMENT EST OBLIGATOIRE, meme s'il n'y en a qu'un.
        //
        // L'ecran choisissait le premier article par defaut. Le jour ou la
        // ferme en tient deux -- ponte et demarrage --, l'agent aurait sorti
        // du mauvais sans rien remarquer, et deux stocks auraient ete faux
        // en meme temps.
        //
        // Avec un seul article, la question ne coute qu'un appui ; avec
        // deux, elle evite une erreur qu'aucun controle ne rattraperait.
        final selected = lines.where((l) => l.item.id == _itemId).firstOrNull;

        if (selected == null) {
          return ListView(
            padding: const EdgeInsets.all(WoussonSpacing.lg),
            children: <Widget>[
              if (_confirmation != null) ...<Widget>[
                WoussonNotification.success(
                  title: 'Enregistre',
                  message: _confirmation!,
                  onDismiss: () => setState(() => _confirmation = null),
                ),
                const SizedBox(height: WoussonSpacing.lg),
              ],
              _FeedPicker(
                lines: lines,
                selectedId: _itemId,
                enabled: !_submitting,
                onSelect: (id) => setState(() {
                  _itemId = id;
                  _quantity = 0;
                }),
              ),
            ],
          );
        }

        final remaining = selected.quantity;
        final autonomy = population == null
            ? null
            : selected.autonomyInDays(population.currentCount);

        return ListView(
          padding: const EdgeInsets.all(WoussonSpacing.lg),
          children: <Widget>[
            if (_confirmation != null) ...<Widget>[
              WoussonNotification.success(
                title: 'Enregistre',
                message: _confirmation!,
                onDismiss: () => setState(() => _confirmation = null),
              ),
              const SizedBox(height: WoussonSpacing.lg),
            ],

            _FeedPicker(
              lines: lines,
              selectedId: selected.item.id,
              enabled: !_submitting,
              onSelect: (id) => setState(() {
                _itemId = id;
                _quantity = 0;
              }),
            ),
            const SizedBox(height: WoussonSpacing.lg),

            _StockCard(line: selected, autonomyInDays: autonomy),
            const SizedBox(height: WoussonSpacing.lg),

            WoussonCounter(
              label: 'Quantite sortie (${selected.item.unit})',
              value: _quantity,
              // Le pas de 1 conviendrait a des sacs, pas a des kilos. Dix
              // est le compromis : un sac d'aliment pese 25 ou 50 kg, et
              // atteindre 50 par pas de 1 demanderait cinquante appuis.
              step: 10,
              // On ne sort pas plus qu'il n'y a. Le serveur laisserait
              // passer -- le stock deviendrait negatif, ce qui n'a aucun
              // sens et fausserait l'autonomie de tout le monde.
              //
              // Stock inconnu : on ne plafonne pas. Bloquer la saisie parce
              // qu'une lecture a echoue empecherait l'agent de faire son
              // travail pour une raison qui ne le concerne pas.
              maximum: remaining == null ? 9999 : remaining.floor(),
              enabled: !_submitting,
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
              label: 'Enregistrer la sortie',
              icon: Icons.check,
              expanded: true,
              loading: _submitting,
              onPressed: _submitting || _quantity == 0
                  ? null
                  : () => _submit(farmId, selected),
            ),
          ],
        );
      },
    );
  }
}

/// Choix du type d'aliment, toujours affiche.
///
/// Il apparait meme quand la ferme n'en tient qu'un seul, et c'est
/// deliberé : le geste reste le meme le jour ou elle en tient deux, et
/// personne n'a a reapprendre l'ecran.
class _FeedPicker extends StatelessWidget {
  const _FeedPicker({
    required this.lines,
    required this.selectedId,
    required this.enabled,
    required this.onSelect,
  });

  final List<StockLine> lines;
  final String? selectedId;
  final bool enabled;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(
          'TYPE D ALIMENT',
          style: theme.textTheme.labelSmall?.copyWith(
            color: WoussonColors.blueLight,
            letterSpacing: 0.8,
          ),
        ),
        const SizedBox(height: WoussonSpacing.sm),
        Wrap(
          spacing: WoussonSpacing.sm,
          runSpacing: WoussonSpacing.sm,
          children: <Widget>[
            for (final line in lines)
              ChoiceChip(
                label: Text(line.item.name),
                selected: line.item.id == selectedId,
                onSelected: enabled ? (_) => onSelect(line.item.id) : null,
              ),
          ],
        ),
        if (selectedId == null) ...<Widget>[
          const SizedBox(height: WoussonSpacing.sm),
          Text(
            'Choisissez l aliment avant de saisir la quantite.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: WoussonColors.blueLight,
            ),
          ),
        ],
      ],
    );
  }
}

class _StockCard extends StatelessWidget {
  const _StockCard({required this.line, required this.autonomyInDays});

  final StockLine line;
  final int? autonomyInDays;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final quantity = line.quantity;
    final low = line.isBelowThreshold ?? false;

    return WoussonCard(
      title: line.item.name,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: <Widget>[
              // Un stock pas encore lu n'est pas un stock vide. « 0 »
              // ferait croire a une rupture et declencherait un achat
              // inutile.
              Text(
                quantity == null ? '—' : quantity.toStringAsFixed(0),
                style: theme.textTheme.displaySmall?.copyWith(
                  color: low
                      ? WoussonColors.redAccent
                      : WoussonColors.bluePrimary,
                ),
              ),
              const SizedBox(width: WoussonSpacing.sm),
              Padding(
                padding: const EdgeInsets.only(bottom: WoussonSpacing.sm),
                child: Text(
                  '${line.item.unit} en stock',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: WoussonColors.blueLight,
                  ),
                ),
              ),
            ],
          ),
          if (autonomyInDays != null) ...<Widget>[
            const SizedBox(height: WoussonSpacing.xs),
            Text(
              autonomyInDays == 0
                  ? 'Moins d un jour d autonomie'
                  : 'Environ $autonomyInDays jours d autonomie',
              style: theme.textTheme.bodySmall?.copyWith(
                color: autonomyInDays! <= 3
                    ? WoussonColors.redAccent
                    : WoussonColors.blueLight,
              ),
            ),
          ],
          if (low) ...<Widget>[
            const SizedBox(height: WoussonSpacing.sm),
            Text(
              'Sous le seuil d alerte. Prevenez le gestionnaire.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: WoussonColors.redAccent,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
