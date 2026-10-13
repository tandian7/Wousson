import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/wousson_colors.dart';
import '../../../app/theme/wousson_theme.dart';
import '../../../core/i18n/l10n.dart';
import '../../../shared/widgets/wousson_badge.dart';
import '../../../shared/widgets/wousson_button.dart';
import '../../../shared/widgets/wousson_loader.dart';
import '../domain/inventory.dart';
import 'inventory_providers.dart';
import 'stock_format.dart';
import 'stock_pagination.dart';

/// Periode d'historique proposee au filtre.
enum ExitPeriod {
  days7(7),
  days30(30),
  days90(90),
  all(null);

  const ExitPeriod(this.days);

  final int? days;

  /// Premier jour couvert, aujourd'hui compris. Nul : tout l'historique.
  DateTime? since(DateTime now) => switch (days) {
    final d? => DateTime(now.year, now.month, now.day - (d - 1)),
    null => null,
  };

  String labelIn(AppLocalizations l) => switch (this) {
    ExitPeriod.days7 => l.invPeriod7,
    ExitPeriod.days30 => l.invPeriod30,
    ExitPeriod.days90 => l.invPeriod90,
    ExitPeriod.all => l.invPeriodAll,
  };
}

/// Historique des sorties d'aliment, bloc de droite de la page Stocks.
///
/// LIT `inventory_movements`, la meme table que les niveaux de
/// l'inventaire (ADR-034). Motif et periode partent au serveur ; la page
/// pagine ce qu'elle a lu.
///
/// UNE PERTE SE LIT EN ROUGE. Elle n'est pas une distribution : la
/// confondre ferait croire que les poules ont mange un sac tombe dans
/// l'eau.
class ExitHistoryBlock extends ConsumerStatefulWidget {
  const ExitHistoryBlock({
    required this.farmId,
    required this.lines,
    required this.compact,
    required this.onNewExit,
    super.key,
  });

  final String farmId;

  /// Tous les articles de la ferme : l'historique en tire noms et unites.
  final List<StockLine> lines;

  /// Presentation telephone : une ligne par sortie, sans en-tete.
  final bool compact;

  /// Ouvre « + Sortie ». Nul sans la permission, ou sans aliment declare.
  final VoidCallback? onNewExit;

  @override
  ConsumerState<ExitHistoryBlock> createState() => _ExitHistoryBlockState();
}

class _ExitHistoryBlockState extends ConsumerState<ExitHistoryBlock> {
  ExitPeriod _period = ExitPeriod.days30;
  InventoryMovementType? _reason;
  int _page = 0;
  int _pageSize = 10;

  @override
  Widget build(BuildContext context) {
    final query = (
      farmId: widget.farmId,
      since: _period.since(DateTime.now()),
      type: _reason,
    );
    final exits = ref.watch(feedExitsProvider(query));

    return StockBlock(
      title: context.l10n.stocksExitsTitle,
      subtitle: context.l10n.stocksExitsSubtitle,
      action: widget.onNewExit == null
          ? null
          : WoussonButton.primary(
              label: context.l10n.invExit,
              icon: Icons.add,
              onPressed: widget.onNewExit,
            ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          _Filters(
            period: _period,
            reason: _reason,
            onPeriod: (value) => setState(() {
              _period = value;
              _page = 0;
            }),
            onReason: (value) => setState(() {
              _reason = value;
              _page = 0;
            }),
          ),
          const Divider(height: 1),
          exits.when(
            loading: () => const Padding(
              padding: EdgeInsets.all(WoussonSpacing.lg),
              child: WoussonLoader.inline(),
            ),
            error: (_, _) => _Message(context.l10n.feedHistoryUnreadable),
            data: _table,
          ),
        ],
      ),
    );
  }

  Widget _table(List<InventoryMovement> list) {
    final l = context.l10n;
    final hasFeed = widget.lines.any(
      (line) => line.item.category == InventoryCategory.feed,
    );
    if (!hasFeed) return _Message(l.feedStockEmpty);

    if (list.isEmpty) {
      final filtered = _reason != null || _period != ExitPeriod.all;
      return _Message(filtered ? l.invExitsNoMatch : l.feedNoExitYet);
    }

    final items = <String, InventoryItem>{
      for (final line in widget.lines) line.item.id: line.item,
    };

    final pageCount = (list.length / _pageSize).ceil();
    final current = _page.clamp(0, pageCount - 1);
    final start = current * _pageSize;
    final shown = list.skip(start).take(_pageSize).toList(growable: false);
    final end = start + shown.length;

    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = !widget.compact && constraints.maxWidth >= _minTableWidth;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            if (wide) ...<Widget>[const _Header(), const Divider(height: 1)],
            for (final movement in shown) ...<Widget>[
              _ExitRow(
                movement: movement,
                item: items[movement.itemId],
                wide: wide,
              ),
              const Divider(height: 1),
            ],
            if (list.length >= feedExitsLimit)
              _Message(l.invExitsLimit(feedExitsLimit)),
            StockPagination(
              summary: list.length > 1
                  ? l.invExitsShowingMany(start + 1, end, list.length)
                  : l.invExitsShowingOne(start + 1, end, list.length),
              page: current,
              pageCount: pageCount,
              pageSize: _pageSize,
              onPage: (value) => setState(() => _page = value),
              onPageSize: (value) => setState(() {
                _pageSize = value;
                _page = 0;
              }),
            ),
          ],
        );
      },
    );
  }
}

/// Largeur sous laquelle les colonnes cedent la place a une ligne repliee.
const double _minTableWidth = 420;

const double _dateWidth = 104;

/// Motif et periode.
class _Filters extends StatelessWidget {
  const _Filters({
    required this.period,
    required this.reason,
    required this.onPeriod,
    required this.onReason,
  });

  final ExitPeriod period;
  final InventoryMovementType? reason;
  final ValueChanged<ExitPeriod> onPeriod;
  final ValueChanged<InventoryMovementType?> onReason;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(WoussonSpacing.md),
      child: Row(
        children: <Widget>[
          Expanded(
            child: DropdownButtonFormField<InventoryMovementType?>(
              initialValue: reason,
              isExpanded: true,
              decoration: InputDecoration(labelText: context.l10n.invReason),
              items: <DropdownMenuItem<InventoryMovementType?>>[
                DropdownMenuItem<InventoryMovementType?>(
                  child: Text(context.l10n.invAllReasons),
                ),
                for (final type in exitTypes)
                  DropdownMenuItem<InventoryMovementType?>(
                    value: type,
                    child: Text(type.labelIn(context.l10n)),
                  ),
              ],
              onChanged: onReason,
            ),
          ),
          const SizedBox(width: WoussonSpacing.md),
          Expanded(
            child: DropdownButtonFormField<ExitPeriod>(
              initialValue: period,
              isExpanded: true,
              decoration: InputDecoration(labelText: context.l10n.invPeriod),
              items: <DropdownMenuItem<ExitPeriod>>[
                for (final p in ExitPeriod.values)
                  DropdownMenuItem<ExitPeriod>(
                    value: p,
                    child: Text(p.labelIn(context.l10n)),
                  ),
              ],
              onChanged: (value) => onPeriod(value ?? ExitPeriod.days30),
            ),
          ),
        ],
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header();

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(
      context,
    ).textTheme.labelLarge?.copyWith(color: WoussonColors.neutralInk);

    Widget cell(String label, {TextAlign align = TextAlign.start}) => Text(
      label,
      maxLines: 1,
      softWrap: false,
      overflow: TextOverflow.ellipsis,
      textAlign: align,
      style: style,
    );

    return Container(
      color: WoussonColors.neutralPaper,
      padding: const EdgeInsets.symmetric(
        horizontal: WoussonSpacing.md,
        vertical: WoussonSpacing.sm,
      ),
      child: Row(
        children: <Widget>[
          SizedBox(width: _dateWidth, child: cell(context.l10n.invColDate)),
          Expanded(flex: 3, child: cell(context.l10n.invArticle)),
          Expanded(flex: 2, child: cell(context.l10n.invReason)),
          Expanded(
            flex: 2,
            child: cell(context.l10n.invColQuantity, align: TextAlign.end),
          ),
        ],
      ),
    );
  }
}

/// Une sortie : date, article, motif, quantite negative.
class _ExitRow extends StatelessWidget {
  const _ExitRow({
    required this.movement,
    required this.item,
    required this.wide,
  });

  final InventoryMovement movement;
  final InventoryItem? item;
  final bool wide;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final loss = movement.type == InventoryMovementType.loss;

    final date = Text(
      wide
          ? formatStockDate(movement.occurredOn)
          : formatShortDate(movement.occurredOn),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: theme.textTheme.bodySmall?.copyWith(
        color: WoussonColors.textMuted,
      ),
    );
    final name = Text(
      item?.name ?? context.l10n.invCatFeed,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: theme.textTheme.bodyMedium,
    );
    final reason = WoussonBadge(
      label: movement.type.labelIn(context.l10n),
      tone: loss ? WoussonBadgeTone.critical : WoussonBadgeTone.neutral,
    );
    final unit = item == null
        ? ''
        : ' ${stockUnitLabel(item!.unit, context.l10n)}';
    final quantity = Text(
      '−${formatStockAmount(movement.quantity)}$unit',
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      textAlign: TextAlign.end,
      style: theme.textTheme.bodyMedium?.copyWith(
        fontWeight: FontWeight.w600,
        color: loss ? WoussonColors.redAccent : WoussonColors.neutralInk,
      ),
    );

    if (wide) {
      return Container(
        constraints: const BoxConstraints(
          minHeight: WoussonTheme.minimumTouchTarget,
        ),
        padding: const EdgeInsets.symmetric(
          horizontal: WoussonSpacing.md,
          vertical: WoussonSpacing.sm,
        ),
        child: Row(
          children: <Widget>[
            SizedBox(width: _dateWidth, child: date),
            Expanded(flex: 3, child: name),
            Expanded(
              flex: 2,
              child: Align(alignment: Alignment.centerLeft, child: reason),
            ),
            Expanded(flex: 2, child: quantity),
          ],
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: WoussonSpacing.md,
        vertical: WoussonSpacing.sm,
      ),
      child: Row(
        children: <Widget>[
          SizedBox(width: 56, child: date),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                name,
                const SizedBox(height: WoussonSpacing.xs),
                reason,
              ],
            ),
          ),
          const SizedBox(width: WoussonSpacing.sm),
          Flexible(child: quantity),
        ],
      ),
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
