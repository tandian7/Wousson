import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../app/theme/wousson_colors.dart';
import '../../../app/theme/wousson_theme.dart';
import '../../../core/i18n/l10n.dart';
import '../../../core/permissions/permissions.dart';
import '../../../shared/widgets/wousson_loader.dart';
import '../../../shared/widgets/wousson_text_field.dart';
import '../domain/inventory.dart';
import 'inventory_providers.dart';
import 'movement_detail_sheet.dart';
import 'stock_format.dart';

/// Sens propose au filtre de l'historique.
enum HistoryDirection {
  all(null),
  entries(true),
  exits(false);

  const HistoryDirection(this.onlyEntries);

  /// `null` : les deux sens.
  final bool? onlyEntries;

  String labelIn(AppLocalizations l) => switch (this) {
    HistoryDirection.all => l.stkAll,
    HistoryDirection.entries => l.stkEntries,
    HistoryDirection.exits => l.stkExits,
  };
}

/// Historique des entrees et des sorties : toute la ferme, ou un article.
///
/// Sens, article et recherche partent au serveur, avant la limite : un
/// filtre applique aux seules lignes lues rendrait une liste tronquee.
class StockHistorySection extends ConsumerStatefulWidget {
  const StockHistorySection({
    required this.farmId,
    required this.lines,
    required this.item,
    super.key,
  });

  final String farmId;

  /// Tous les articles de la ferme : l'historique en tire noms et unites.
  final List<StockLine> lines;

  /// Article choisi. Nul : tous les articles.
  final InventoryItem? item;

  @override
  ConsumerState<StockHistorySection> createState() =>
      _StockHistorySectionState();
}

class _StockHistorySectionState extends ConsumerState<StockHistorySection> {
  final _searchController = TextEditingController();
  HistoryDirection _direction = HistoryDirection.all;
  String _search = '';
  int _limit = stockHistoryPage;

  @override
  void didUpdateWidget(StockHistorySection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.item?.id != widget.item?.id) _limit = stockHistoryPage;
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _applySearch(String value) => setState(() {
    _search = value.trim();
    _limit = stockHistoryPage;
  });

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final history = ref.watch(
      stockHistoryWithAuthorsProvider((
        farmId: widget.farmId,
        itemId: widget.item?.id,
        entries: _direction.onlyEntries,
        search: _search,
        limit: _limit,
      )),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Wrap(
          spacing: WoussonSpacing.sm,
          runSpacing: WoussonSpacing.sm,
          children: <Widget>[
            for (final d in HistoryDirection.values)
              _DirectionPill(
                label: d.labelIn(l),
                selected: d == _direction,
                onTap: () => setState(() {
                  _direction = d;
                  _limit = stockHistoryPage;
                }),
              ),
          ],
        ),
        const SizedBox(height: WoussonSpacing.md),
        // La recherche part au serveur : elle se lance a la validation, ou
        // quand le champ est vide, pas a chaque lettre.
        WoussonTextField.search(
          label: l.stkSearch,
          controller: _searchController,
          suffix: _searchController.text.isEmpty
              ? null
              : IconButton(
                  icon: const Icon(Icons.close, size: 20),
                  tooltip: l.invClearSearch,
                  onPressed: () {
                    _searchController.clear();
                    _applySearch('');
                  },
                ),
          onChanged: (value) {
            if (value.isEmpty) {
              _applySearch('');
            } else {
              setState(() {});
            }
          },
          onSubmitted: _applySearch,
        ),
        const SizedBox(height: WoussonSpacing.md),
        history.when(
          loading: () => const Padding(
            padding: EdgeInsets.all(WoussonSpacing.lg),
            child: WoussonLoader.inline(),
          ),
          error: (_, _) => _Message(l.invHistoryUnreadable),
          data: (data) => _list(data.movements, data.authors),
        ),
      ],
    );
  }

  Widget _list(List<InventoryMovement> list, Map<String, String> authors) {
    final l = context.l10n;
    if (list.isEmpty) {
      final filtered = _direction != HistoryDirection.all || _search.isNotEmpty;
      return _Message(
        filtered
            ? l.stkNoMatch
            : (widget.item == null ? l.stkNoMovementYet : l.invNoMovement),
      );
    }

    final items = <String, InventoryItem>{
      for (final line in widget.lines) line.item.id: line.item,
    };

    return LayoutBuilder(
      builder: (context, constraints) {
        final table = constraints.maxWidth >= _tableMinWidth;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            if (table) ...<Widget>[
              const _HeaderRow(),
              const Divider(height: 1),
            ],
            for (final movement in list) ...<Widget>[
              HistoryRow(
                farmId: widget.farmId,
                movement: movement,
                item: items[movement.itemId],
                author: switch (movement.createdBy) {
                  final id? => authors[id],
                  null => null,
                },
                showItem: widget.item == null,
                table: table,
              ),
              const Divider(height: 1),
            ],
            if (list.length >= _limit)
              Padding(
                padding: const EdgeInsets.only(top: WoussonSpacing.sm),
                child: TextButton(
                  onPressed: () => setState(() => _limit += stockHistoryPage),
                  child: Text(l.stkShowMore),
                ),
              ),
          ],
        );
      },
    );
  }
}

/// En dessous, les six colonnes cedent la place a des lignes repliees.
const double _tableMinWidth = 440;

const double _dateWidth = 84;
const double _typeWidth = 32;
const int _reasonFlex = 7;
const int _quantityFlex = 5;
const int _originFlex = 4;
const int _authorFlex = 5;
const double _actionsWidth = 40;

class _DirectionPill extends StatelessWidget {
  const _DirectionPill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? WoussonColors.bluePrimary : WoussonColors.white,
        shape: RoundedRectangleBorder(
          borderRadius: WoussonRadius.controlBorder,
          side: BorderSide(
            color: selected ? WoussonColors.bluePrimary : WoussonColors.border,
          ),
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: WoussonRadius.controlBorder,
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minWidth: 88,
              minHeight: WoussonTheme.minimumTouchTarget,
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: WoussonSpacing.md,
              ),
              child: Center(
                widthFactor: 1,
                child: Text(
                  label,
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: selected
                        ? WoussonColors.white
                        : WoussonColors.bluePrimary,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _HeaderRow extends StatelessWidget {
  const _HeaderRow();

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final style = Theme.of(
      context,
    ).textTheme.labelMedium?.copyWith(color: WoussonColors.textMuted);

    Widget cell(String label, {int? flex, double? width, bool end = false}) {
      final text = Text(
        label,
        maxLines: 1,
        softWrap: false,
        overflow: TextOverflow.ellipsis,
        textAlign: end ? TextAlign.end : TextAlign.start,
        style: style,
      );
      return width == null
          ? Expanded(flex: flex!, child: text)
          : SizedBox(width: width, child: text);
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: WoussonSpacing.sm),
      child: Row(
        children: <Widget>[
          cell(l.invColDate, width: _dateWidth),
          cell(l.invColType, width: _typeWidth + WoussonSpacing.sm),
          cell(l.invReason, flex: _reasonFlex),
          cell(l.invColQuantity, flex: _quantityFlex, end: true),
          const SizedBox(width: WoussonSpacing.md),
          cell(l.stkOrigin, flex: _originFlex),
          cell(l.stkAuthor, flex: _authorFlex),
          const SizedBox(width: _actionsWidth),
        ],
      ),
    );
  }
}

/// Un mouvement. Un appui ouvre son detail : montants, fournisseur,
/// conditionnement, note, corrections, et les gestes Corriger et Annuler.
///
/// LES GESTES SONT AUSSI SUR LA LIGNE. La recette du 12 decembre n'a pas
/// trouve « Corriger » sur une sortie manuelle, et l'a compensee par une
/// correction en hausse separee : le stock etait juste, la consommation
/// fausse (ADR-036).
class HistoryRow extends ConsumerWidget {
  const HistoryRow({
    required this.farmId,
    required this.movement,
    required this.item,
    required this.author,
    required this.showItem,
    required this.table,
    super.key,
  });

  final String farmId;
  final InventoryMovement movement;
  final InventoryItem? item;

  /// Nul : auteur absent ou illisible. L'ecran ne l'invente pas.
  final String? author;

  /// Tous les articles affiches : le nom de l'article suit le motif.
  final bool showItem;

  /// Six colonnes, ou une ligne repliee.
  final bool table;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final m = movement;
    final entry = m.type.isEntry;
    final adjustable =
        item != null &&
        m.isAdjustable &&
        ref.watch(accessProvider).can(Permissions.inventoryUpdate);
    final actions = _RowActions(
      onDetail: () => showMovementDetailSheet(
        context,
        farmId: farmId,
        movement: m,
        item: item,
        authorName: author,
      ),
      onAdjust: adjustable
          ? (cancel) => showModalBottomSheet<bool>(
              context: context,
              isScrollControlled: true,
              builder: (_) => AdjustMovementSheet(
                farmId: farmId,
                original: m,
                item: item,
                cancel: cancel,
              ),
            )
          : null,
    );
    final cancelled = m.status == MovementStatus.cancelled;
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: WoussonColors.textMuted,
    );
    final unit = item == null ? '' : ' ${stockUnitLabel(item!.unit, l)}';
    final recorded = m.createdAt;
    final late =
        recorded != null &&
        DateUtils.dateOnly(recorded) != DateUtils.dateOnly(m.occurredOn);

    final quantity = Text(
      '${entry ? '+' : '−'}${formatStockAmount(m.quantity)}$unit',
      maxLines: 1,
      softWrap: false,
      overflow: TextOverflow.ellipsis,
      textAlign: TextAlign.end,
      style: theme.textTheme.bodyMedium?.copyWith(
        fontWeight: FontWeight.w600,
        color: entry ? WoussonColors.positive : WoussonColors.redAccent,
        // Un mouvement annule reste lisible, mais barre : son effet est
        // compense par le mouvement inverse.
        decoration: cancelled ? TextDecoration.lineThrough : null,
      ),
    );

    final type = Tooltip(
      message: entry ? l.stkEntry : l.stkExit,
      child: Icon(
        entry ? Icons.arrow_upward : Icons.arrow_downward,
        size: 18,
        color: entry ? WoussonColors.positive : WoussonColors.redAccent,
      ),
    );

    final reason = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Wrap(
          spacing: WoussonSpacing.xs,
          runSpacing: WoussonSpacing.xs,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: <Widget>[
            Text(movementLabel(m, l), style: theme.textTheme.bodyMedium),
            MovementStatusBadge(status: m.status),
          ],
        ),
        if (showItem)
          Text(
            item?.name ?? l.invUnknown,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: muted,
          ),
        // LE BON SE VOIT DANS LA LISTE. Il ne s'imprimait que depuis le
        // detail, et l'essai du 18 novembre a conclu qu'il n'existait pas.
        if (m.voucherNumber != null)
          Text(
            l.stkVoucherInRow(m.voucherNumber!),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: muted,
          ),
      ],
    );

    final origin = m.fromExpense
        ? l.stkOriginExpense
        : (m.automatic ? l.stkOriginAuto : l.stkOriginManual);
    final who = author ?? l.commonNotProvided;
    final date = formatStockDate(m.occurredOn);

    return InkWell(
      onTap: () => showMovementDetailSheet(
        context,
        farmId: farmId,
        movement: m,
        item: item,
        authorName: author,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: WoussonSpacing.sm),
        child: table
            ? Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  SizedBox(
                    width: _dateWidth,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          date,
                          maxLines: 1,
                          softWrap: false,
                          style: theme.textTheme.bodySmall,
                        ),
                        if (late)
                          Text(
                            l.stkRecordedOn(formatShortDate(recorded)),
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: WoussonColors.textMuted,
                            ),
                          ),
                      ],
                    ),
                  ),
                  SizedBox(width: _typeWidth, child: type),
                  const SizedBox(width: WoussonSpacing.sm),
                  Expanded(flex: _reasonFlex, child: reason),
                  Expanded(flex: _quantityFlex, child: quantity),
                  const SizedBox(width: WoussonSpacing.md),
                  Expanded(
                    flex: _originFlex,
                    child: Text(
                      origin,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                  Expanded(
                    flex: _authorFlex,
                    child: Text(
                      who,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: author == null ? muted : theme.textTheme.bodySmall,
                    ),
                  ),
                  SizedBox(width: _actionsWidth, child: actions),
                ],
              )
            : Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Padding(padding: const EdgeInsets.only(top: 2), child: type),
                  const SizedBox(width: WoussonSpacing.sm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        reason,
                        const SizedBox(height: WoussonSpacing.xs),
                        Text('$date, $origin, $who', style: muted),
                      ],
                    ),
                  ),
                  const SizedBox(width: WoussonSpacing.sm),
                  quantity,
                  SizedBox(width: _actionsWidth, child: actions),
                ],
              ),
      ),
    );
  }
}

/// Le detail, et pour un mouvement manuel encore actif, Corriger et Annuler.
class _RowActions extends StatelessWidget {
  const _RowActions({required this.onDetail, required this.onAdjust});

  final VoidCallback onDetail;

  /// Nul : rien a corriger, ou pas le droit. `true` annule.
  final void Function(bool cancel)? onAdjust;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final adjust = onAdjust;

    return PopupMenuButton<void>(
      tooltip: l.invActions,
      padding: EdgeInsets.zero,
      icon: const Icon(
        Icons.more_vert,
        size: 20,
        color: WoussonColors.textMuted,
      ),
      itemBuilder: (context) => <PopupMenuEntry<void>>[
        PopupMenuItem<void>(onTap: onDetail, child: Text(l.stkSeeDetail)),
        if (adjust != null) ...<PopupMenuEntry<void>>[
          PopupMenuItem<void>(
            onTap: () => adjust(false),
            child: Text(l.stkCorrect),
          ),
          PopupMenuItem<void>(
            onTap: () => adjust(true),
            child: Text(l.stkCancel),
          ),
        ],
      ],
    );
  }
}

class _Message extends StatelessWidget {
  const _Message(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(WoussonSpacing.lg),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: Theme.of(
          context,
        ).textTheme.bodyMedium?.copyWith(color: WoussonColors.textMuted),
      ),
    );
  }
}
