import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../app/theme/wousson_colors.dart';
import '../../../app/theme/wousson_theme.dart';
import '../../../core/i18n/l10n.dart';
import '../../../core/permissions/permissions.dart';
import '../../../shared/utils/french_number.dart';
import '../../../shared/widgets/wousson_badge.dart';
import '../../../shared/widgets/wousson_button.dart';
import '../../livestock/presentation/livestock_providers.dart';
import '../domain/inventory.dart';
import 'inventory_providers.dart';
import 'movement_history.dart';
import 'movement_sheet.dart';
import 'stock_format.dart';

/// Largeur du panneau lateral sur grand ecran.
const double kItemPanelWidth = 400;

/// Ouvre le detail en feuille, quand la largeur ne permet pas le panneau.
void showItemDetailSheet(
  BuildContext context, {
  required String farmId,
  required InventoryItem item,
}) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (context) => SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.9,
        ),
        child: ItemDetailPanel(
          farmId: farmId,
          item: item,
          onClose: () => Navigator.of(context).pop(),
        ),
      ),
    ),
  );
}

/// Detail d'un article : son niveau, ses informations, ses mouvements.
///
/// C'EST ICI QUE L'ON ECRIT. « Entree » et « Sortie » ne sont pas sur les
/// lignes du tableau : deux boutons par ligne y coutaient la hauteur de
/// trois articles, alors qu'on ne saisit un mouvement que sur celui qu'on a
/// d'abord cherche.
///
/// LE NIVEAU EST RELU, pas recu. Une saisie faite depuis ce panneau invalide
/// `stockProvider`, et le chiffre affiche ici bouge avec elle.
///
/// LE MEME WIDGET SERT DE PANNEAU ET DE FEUILLE. Un second exemplaire pour
/// telephone finirait par diverger de celui-ci sans que rien ne le signale.
class ItemDetailPanel extends ConsumerStatefulWidget {
  const ItemDetailPanel({
    required this.farmId,
    required this.item,
    required this.onClose,
    super.key,
  });

  final String farmId;
  final InventoryItem item;
  final VoidCallback onClose;

  @override
  ConsumerState<ItemDetailPanel> createState() => _ItemDetailPanelState();
}

class _ItemDetailPanelState extends ConsumerState<ItemDetailPanel> {
  /// L'historique complet remplace les cinq dernieres lignes.
  ///
  /// C'EST LUI QUI PORTE L'ANNULATION. Contre-passer un mouvement est un
  /// geste rare et lourd : il n'a rien a faire dans un apercu qu'on lit
  /// vingt fois par jour.
  bool _showAll = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final item = widget.item;
    final farmId = widget.farmId;

    final canWrite = ref.watch(accessProvider).can(Permissions.inventoryCreate);
    // L'effectif de la categorie nourrie, pas le total.
    final population = ref.watch(farmPopulationProvider(farmId)).value;
    final fed = item.livestockCategory;
    final hensPresent = population == null || fed == null
        ? 0
        : population.countOf(fed);

    final line = ref
        .watch(stockProvider(farmId))
        .value
        ?.where((l) => l.item.id == item.id)
        .firstOrNull;

    final quantity = line?.quantity;
    final low = line?.isBelowThreshold ?? false;
    final autonomy = line?.autonomyInDays(hensPresent);
    final unit = stockUnitLabel(item.unit, context.l10n);
    final threshold = item.reorderThreshold;

    final history = ref.watch(
      itemHistoryProvider((farmId: farmId, itemId: item.id)),
    );
    final lastEntry = history.value?.movements.firstOrNull;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(
            WoussonSpacing.lg,
            WoussonSpacing.sm,
            WoussonSpacing.sm,
            0,
          ),
          child: Row(
            children: <Widget>[
              const Spacer(),
              IconButton(
                icon: const Icon(Icons.close),
                color: WoussonColors.textMuted,
                tooltip: context.l10n.invCloseDetail,
                onPressed: widget.onClose,
              ),
            ],
          ),
        ),

        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(
              WoussonSpacing.lg,
              0,
              WoussonSpacing.lg,
              WoussonSpacing.lg,
            ),
            children: <Widget>[
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(item.name, style: theme.textTheme.titleMedium),
                  const SizedBox(height: WoussonSpacing.xs),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: WoussonBadge(
                      label: item.category.labelIn(context.l10n),
                      tone: WoussonBadgeTone.positive,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: WoussonSpacing.md),

              // Les deux chiffres cote a cote : « ce qui reste » ne se lit
              // qu'en regard de « a partir de quand il manque ».
              //
              // `IntrinsicHeight` et non `stretch` : dans une liste, la
              // hauteur disponible est infinie, et une colonne etiree n'a
              // rien a quoi s'etirer.
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Expanded(
                      child: _Figure(
                        label: context.l10n.invCurrentStock,
                        // Un stock pas encore lu n'est pas un stock vide.
                        value: quantity == null
                            ? context.l10n.invUnknown
                            : formatStockAmount(quantity),
                        unit: unit,
                        tone: low
                            ? WoussonColors.redAccent
                            : WoussonColors.bluePrimary,
                      ),
                    ),
                    const SizedBox(width: WoussonSpacing.sm),
                    Expanded(
                      child: _Figure(
                        label: context.l10n.invAlertThreshold,
                        value: threshold == null
                            ? context.l10n.invNone
                            : formatStockAmount(threshold),
                        unit: threshold == null ? '' : unit,
                        tone: WoussonColors.neutralInk,
                      ),
                    ),
                  ],
                ),
              ),

              if (autonomy != null) ...<Widget>[
                const SizedBox(height: WoussonSpacing.sm),
                Text(
                  context.l10n.invAutonomy(
                    autonomy,
                    fed?.countIn(hensPresent, context.l10n) ??
                        context.l10n.invBirds(formatInteger(hensPresent)),
                  ),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: autonomy <= 3
                        ? WoussonColors.redAccent
                        : WoussonColors.textMuted,
                  ),
                ),
              ],

              if (canWrite) ...<Widget>[
                const SizedBox(height: WoussonSpacing.md),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: WoussonButton.primary(
                        label: context.l10n.invEntry,
                        icon: Icons.arrow_downward,
                        onPressed: () => showMovementSheet(
                          context,
                          farmId: farmId,
                          item: item,
                          entry: true,
                        ),
                      ),
                    ),
                    const SizedBox(width: WoussonSpacing.sm),
                    Expanded(
                      child: WoussonButton.secondary(
                        label: context.l10n.invExit,
                        icon: Icons.arrow_upward,
                        onPressed: () => showMovementSheet(
                          context,
                          farmId: farmId,
                          item: item,
                          entry: false,
                        ),
                      ),
                    ),
                  ],
                ),
              ],

              const Divider(height: WoussonSpacing.xl),
              _SectionTitle(label: context.l10n.invInformation),
              const SizedBox(height: WoussonSpacing.sm),
              _InfoRow(
                label: context.l10n.invCategory,
                value: item.category.labelIn(context.l10n),
              ),
              _InfoRow(label: context.l10n.invUnit, value: item.unit),
              _InfoRow(
                label: context.l10n.invLastUpdate,
                // L'INSTANT DE LA DERNIERE ECRITURE, pas la date du dernier
                // fait. `inventory_levels.last_movement_on` est une date
                // nue : elle ne peut pas porter d'heure.
                value: lastEntry?.createdAt == null
                    ? context.l10n.invNoneFem
                    : formatStockDateTime(lastEntry!.createdAt!),
              ),

              const Divider(height: WoussonSpacing.xl),
              _SectionTitle(
                label: _showAll
                    ? context.l10n.invFullHistory
                    : context.l10n.invRecentHistory,
              ),
              const SizedBox(height: WoussonSpacing.sm),
              _History(
                farmId: farmId,
                item: item,
                canWrite: canWrite,
                showAll: _showAll,
                onShowAll: () => setState(() => _showAll = true),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Un chiffre encadre, avec son libelle et son unite.
class _Figure extends StatelessWidget {
  const _Figure({
    required this.label,
    required this.value,
    required this.unit,
    required this.tone,
  });

  final String label;
  final String value;
  final String unit;
  final Color tone;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      padding: const EdgeInsets.all(WoussonSpacing.md),
      decoration: BoxDecoration(
        color: WoussonColors.white,
        borderRadius: WoussonRadius.cardBorder,
        border: Border.all(color: WoussonColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall?.copyWith(
              color: WoussonColors.textMuted,
            ),
          ),
          const SizedBox(height: WoussonSpacing.xs),
          Text.rich(
            TextSpan(
              children: <InlineSpan>[
                TextSpan(
                  text: value,
                  style: theme.textTheme.headlineSmall?.copyWith(color: tone),
                ),
                if (unit.isNotEmpty)
                  TextSpan(
                    text: ' $unit',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: WoussonColors.textMuted,
                    ),
                  ),
              ],
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) =>
      Text(label, style: Theme.of(context).textTheme.titleSmall);
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.only(bottom: WoussonSpacing.sm),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Expanded(
            child: Text(
              label,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: WoussonColors.textMuted,
              ),
            ),
          ),
          const SizedBox(width: WoussonSpacing.sm),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: theme.textTheme.bodyMedium,
            ),
          ),
        ],
      ),
    );
  }
}

/// L'historique de l'article : cinq lignes, puis tout.
class _History extends ConsumerWidget {
  const _History({
    required this.farmId,
    required this.item,
    required this.canWrite,
    required this.showAll,
    required this.onShowAll,
  });

  final String farmId;
  final InventoryItem item;
  final bool canWrite;
  final bool showAll;
  final VoidCallback onShowAll;

  static const int _preview = 5;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final history = ref.watch(
      itemHistoryProvider((farmId: farmId, itemId: item.id)),
    );

    Widget message(String text) => Padding(
      padding: const EdgeInsets.symmetric(vertical: WoussonSpacing.sm),
      child: Text(
        text,
        style: theme.textTheme.bodySmall?.copyWith(
          color: WoussonColors.textMuted,
        ),
      ),
    );

    return history.when(
      loading: () => const Padding(
        padding: EdgeInsets.symmetric(vertical: WoussonSpacing.sm),
        child: LinearProgressIndicator(),
      ),
      // Un historique illisible se dit. Le taire laisserait croire que
      // l'article n'a jamais bouge.
      error: (error, _) => message(context.l10n.invHistoryUnreadable),
      data: (data) {
        final movements = data.movements;
        if (movements.isEmpty) {
          return message(context.l10n.invNoMovement);
        }

        // L'HISTORIQUE COMPLET GARDE L'ANNULATION, l'apercu ne l'a pas :
        // c'est une correction comptable, pas un geste de consultation.
        if (showAll) {
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              for (final movement in movements)
                MovementLine(
                  movement: movement,
                  farmId: farmId,
                  canWrite: canWrite,
                  unit: item.unit,
                  item: item,
                ),
            ],
          );
        }

        final recent = movements.take(_preview).toList(growable: false);

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const _HistoryHeader(),
            const Divider(height: WoussonSpacing.md),
            for (final movement in recent)
              _HistoryRow(
                movement: movement,
                unit: item.unit,
                author: movement.createdBy == null
                    ? null
                    : data.authors[movement.createdBy],
              ),
            const SizedBox(height: WoussonSpacing.sm),
            TextButton(
              onPressed: onShowAll,
              child: Text(
                movements.length > _preview
                    ? context.l10n.invSeeAllHistoryCount(movements.length)
                    : context.l10n.invSeeAllHistory,
              ),
            ),
          ],
        );
      },
    );
  }
}

/// Assez large pour « 02/09/2026 » d'un seul tenant.
///
/// Trop etroite, la date passait a la ligne : la ligne grandissait, et le
/// type, centre par defaut dans une rangee, se retrouvait sous la date
/// au lieu d'etre a cote. D'ou aussi l'alignement en haut ci-dessous, qui
/// tient meme si une cellule se replie un jour.
const double _historyDateWidth = 92;
const double _historyTypeWidth = 60;

class _HistoryHeader extends StatelessWidget {
  const _HistoryHeader();

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(
      context,
    ).textTheme.bodySmall?.copyWith(color: WoussonColors.textMuted);

    Widget cell(String label, [double? width]) {
      final text = Text(
        label,
        maxLines: 1,
        softWrap: false,
        overflow: TextOverflow.ellipsis,
        style: style,
      );
      return width == null
          ? Expanded(child: text)
          : SizedBox(width: width, child: text);
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        cell(context.l10n.invColDate, _historyDateWidth),
        cell(context.l10n.invColType, _historyTypeWidth),
        cell(context.l10n.invColQuantity),
        cell(context.l10n.invColUser),
      ],
    );
  }
}

class _HistoryRow extends StatelessWidget {
  const _HistoryRow({
    required this.movement,
    required this.unit,
    required this.author,
  });

  final InventoryMovement movement;
  final String unit;
  final String? author;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final entry = movement.type.isEntry;

    return Padding(
      padding: const EdgeInsets.only(bottom: WoussonSpacing.sm),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          SizedBox(
            width: _historyDateWidth,
            child: Text(
              formatStockDate(movement.occurredOn),
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall,
            ),
          ),
          SizedBox(
            width: _historyTypeWidth,
            child: Text(
              entry ? context.l10n.invEntry : context.l10n.invExit,
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall,
            ),
          ),
          Expanded(
            child: Text(
              '${entry ? '+' : '−'}${formatStockAmount(movement.quantity)} '
              '${stockUnitLabel(unit, context.l10n)}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall?.copyWith(
                color: entry
                    ? WoussonColors.bluePrimary
                    : WoussonColors.redAccent,
              ),
            ),
          ),
          Expanded(
            child: Text(
              // Un auteur inconnu se dit « Non renseigné ». Les mouvements anterieurs
              // a la migration `auteur_du_mouvement_de_stock` n'en portent
              // aucun, et en deviner un fabriquerait une trace d'audit.
              author ?? context.l10n.commonNotProvided,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall?.copyWith(
                color: author == null ? WoussonColors.textMuted : null,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
