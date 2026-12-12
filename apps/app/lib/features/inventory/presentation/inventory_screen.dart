import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../app/theme/wousson_colors.dart';
import '../../../app/theme/wousson_theme.dart';
import '../../../core/i18n/l10n.dart';
import '../../../core/permissions/permissions.dart';
import '../../../shared/widgets/wousson_badge.dart';
import '../../../shared/widgets/wousson_button.dart';
import '../../../shared/widgets/wousson_card.dart';
import '../../../shared/widgets/wousson_error_state.dart';
import '../../../shared/widgets/wousson_loader.dart';
import '../../../shared/widgets/wousson_notification.dart';
import '../../../shared/widgets/wousson_text_field.dart';
import '../../farms/presentation/current_farm_guard.dart';
import '../domain/inventory.dart';
import 'feed_exit_sheet.dart';
import 'inventory_providers.dart';
import 'item_detail_panel.dart';
import 'movement_sheet.dart';
import 'stock_format.dart';
import 'stock_pagination.dart';

/// Stocks : l'inventaire a gauche, le detail et l'historique a droite.
///
/// Sous [_sideBySideWidth], le panneau passe sous l'inventaire.
///
/// LE NIVEAU N'EST PAS STOCKE. Il vient de la vue `inventory_levels`, somme
/// des mouvements (ADR-003). Une saisie relit l'inventaire et l'historique.
///
/// LIT SUPABASE (ADR-008). Sans reseau, l'ecran ne montre rien et le dit.
class InventoryScreen extends ConsumerWidget {
  const InventoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return CurrentFarmGuard(
      builder: (context, farmId) => _StocksPage(farmId: farmId),
    );
  }
}

/// Etat d'un article, tel que le filtre le nomme.
enum _StockState {
  all,
  normal,
  low;

  String labelIn(AppLocalizations l) => switch (this) {
    _StockState.all => l.invStateAll,
    _StockState.normal => l.invStateNormal,
    _StockState.low => l.invStateLow,
  };
}

/// Colonne de tri.
enum _SortBy { name, quantity }

/// Largeur de contenu a partir de laquelle le panneau tient a droite.
const double _sideBySideWidth = 1100;

/// Part de l'inventaire et du panneau, cote a cote.
const int _inventoryFlex = 62;
const int _panelFlex = 38;

class _StocksPage extends ConsumerStatefulWidget {
  const _StocksPage({required this.farmId});

  final String farmId;

  @override
  ConsumerState<_StocksPage> createState() => _StocksPageState();
}

class _StocksPageState extends ConsumerState<_StocksPage> {
  final _searchController = TextEditingController();
  final _panelKey = GlobalKey();

  String _query = '';
  InventoryCategory? _category;
  _StockState _state = _StockState.all;
  _SortBy _sortBy = _SortBy.name;
  bool _ascending = true;

  int _page = 0;
  int _pageSize = 10;

  /// Ce que la derniere sortie a enregistre, dit en haut de la page.
  String? _confirmation;

  /// Article choisi : le panneau le detaille et l'historique s'y restreint.
  InventoryItem? _selected;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  /// Les filtres ne touchent QUE l'affichage : ils trient une liste deja
  /// lue, sans seconde requete ni seconde definition du mot « faible ».
  List<StockLine> _visible(List<StockLine> lines) {
    final needle = _query.trim().toLowerCase();

    final kept = lines.where((line) {
      if (_category != null && line.item.category != _category) return false;

      final below = line.isBelowThreshold;
      if (_state == _StockState.low && below != true) return false;
      // Sans seuil, l'article n'est pas « normal » : personne n'a dit a
      // partir de quand il manque. Il ne repond a aucun des deux filtres.
      if (_state == _StockState.normal && below != false) return false;

      if (needle.isNotEmpty && !line.item.name.toLowerCase().contains(needle)) {
        return false;
      }
      return true;
    }).toList();

    kept.sort((a, b) {
      final order = switch (_sortBy) {
        _SortBy.name => a.item.name.toLowerCase().compareTo(
          b.item.name.toLowerCase(),
        ),
        // Un niveau inconnu se range en dernier dans les deux sens : il ne
        // vaut ni plus ni moins que zero, il n'est pas connu.
        _SortBy.quantity => switch ((a.quantity, b.quantity)) {
          (null, null) => 0,
          (null, _) => 1,
          (_, null) => -1,
          (final x?, final y?) => x.compareTo(y),
        },
      };
      return _ascending ? order : -order;
    });

    return kept;
  }

  void _sort(_SortBy column) {
    setState(() {
      if (_sortBy == column) {
        _ascending = !_ascending;
      } else {
        _sortBy = column;
        _ascending = true;
      }
      _page = 0;
    });
  }

  void _clearFilters() {
    setState(() {
      _searchController.clear();
      _query = '';
      _category = null;
      _state = _StockState.all;
      _page = 0;
    });
  }

  /// Choisit un article. Quand le panneau est sous l'inventaire, la page
  /// descend jusqu'a lui : sinon le choix ne se verrait pas.
  void _select(InventoryItem item, {required bool scroll}) {
    setState(() => _selected = item);
    if (!scroll) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final target = _panelKey.currentContext;
      if (target == null || !target.mounted) return;
      Scrollable.ensureVisible(
        target,
        duration: const Duration(milliseconds: 250),
      );
    });
  }

  Future<void> _newExit(List<StockLine> feed) async {
    final message = await showFeedExitSheet(
      context,
      farmId: widget.farmId,
      lines: feed,
    );
    if (!mounted || message == null) return;
    setState(() => _confirmation = message);
  }

  @override
  Widget build(BuildContext context) {
    final farmId = widget.farmId;
    final stock = ref.watch(stockProvider(farmId));
    final access = ref.watch(accessProvider);
    final canWrite = access.can(Permissions.inventoryCreate);
    final canExit = access.can(Permissions.inventoryConsume);

    return Scaffold(
      body: stock.when(
        loading: () => WoussonLoader(message: context.l10n.invLoading),
        error: (error, _) => WoussonErrorState(
          title: context.l10n.invUnavailableTitle,
          description: context.l10n.invUnavailableDescription,
          details: '$error',
          onRetry: () => ref.invalidate(stockProvider(farmId)),
        ),
        data: (lines) {
          final feed = <StockLine>[
            for (final line in lines)
              if (line.item.category == InventoryCategory.feed) line,
          ];
          final compact = WoussonLayout.of(
            MediaQuery.sizeOf(context).width,
          ).isMobile;

          // Un article supprime ou d'une autre ferme ne reste pas choisi.
          final selected = lines
              .where((line) => line.item.id == _selected?.id)
              .firstOrNull
              ?.item;

          return RefreshIndicator(
            // Sans miroir local, c'est le seul moyen de revoir ce qu'un
            // autre appareil a saisi.
            onRefresh: () async {
              invalidateStock(ref, farmId);
              await ref.read(stockProvider(farmId).future);
            },
            child: LayoutBuilder(
              builder: (context, constraints) {
                final sideBySide =
                    constraints.maxWidth >=
                    _sideBySideWidth + WoussonSpacing.lg * 2;

                final inventory = _InventoryBlock(
                  lines: lines,
                  visible: _visible(lines),
                  farmId: farmId,
                  canWrite: canWrite,
                  compact: compact,
                  selectedId: selected?.id,
                  controller: _searchController,
                  query: _query,
                  category: _category,
                  state: _state,
                  sortBy: _sortBy,
                  ascending: _ascending,
                  page: _page,
                  pageSize: _pageSize,
                  onQuery: (value) => setState(() {
                    _query = value;
                    _page = 0;
                  }),
                  onCategory: (value) => setState(() {
                    _category = value;
                    _page = 0;
                  }),
                  onState: (value) => setState(() {
                    _state = value;
                    _page = 0;
                  }),
                  onSort: _sort,
                  onPage: (value) => setState(() => _page = value),
                  onPageSize: (value) => setState(() {
                    _pageSize = value;
                    _page = 0;
                  }),
                  onClearFilters: _clearFilters,
                  onSelect: (item) => _select(item, scroll: !sideBySide),
                );

                final panel = StockSidePanel(
                  key: _panelKey,
                  farmId: farmId,
                  lines: lines,
                  item: selected,
                  onClearItem: () => setState(() => _selected = null),
                  onNewExit: canExit && feed.isNotEmpty
                      ? () => _newExit(feed)
                      : null,
                );

                return ListView(
                  padding: EdgeInsets.all(
                    compact ? WoussonSpacing.md : WoussonSpacing.lg,
                  ),
                  children: <Widget>[
                    _PageHeader(
                      onNewItem: canWrite
                          ? () => showNewItemSheet(context, farmId: farmId)
                          : null,
                    ),
                    const SizedBox(height: WoussonSpacing.lg),
                    if (_confirmation != null) ...<Widget>[
                      WoussonNotification.success(
                        title: context.l10n.lsSaved,
                        message: _confirmation!,
                        onDismiss: () => setState(() => _confirmation = null),
                      ),
                      const SizedBox(height: WoussonSpacing.lg),
                    ],
                    _Indicators(farmId: farmId, lines: lines),
                    const SizedBox(height: WoussonSpacing.lg),
                    if (sideBySide)
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Expanded(flex: _inventoryFlex, child: inventory),
                          const SizedBox(width: WoussonSpacing.lg),
                          Expanded(flex: _panelFlex, child: panel),
                        ],
                      )
                    else ...<Widget>[
                      inventory,
                      const SizedBox(height: WoussonSpacing.lg),
                      panel,
                    ],
                  ],
                );
              },
            ),
          );
        },
      ),
    );
  }
}

/// Sous-titre et « + Article ». Le titre « Stocks » est celui de la barre
/// du shell : le repeter ici l'afficherait deux fois.
class _PageHeader extends StatelessWidget {
  const _PageHeader({required this.onNewItem});

  /// Nul sans la permission.
  final VoidCallback? onNewItem;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        Expanded(
          child: Text(
            context.l10n.stocksPageSubtitle,
            style: Theme.of(
              context,
            ).textTheme.bodyLarge?.copyWith(color: WoussonColors.textMuted),
          ),
        ),
        if (onNewItem != null) ...<Widget>[
          const SizedBox(width: WoussonSpacing.md),
          WoussonButton.primary(
            label: context.l10n.invArticle,
            icon: Icons.add,
            onPressed: onNewItem,
          ),
        ],
      ],
    );
  }
}

/// Trois chiffres : articles, alertes, sorties des sept derniers jours.
class _Indicators extends ConsumerWidget {
  const _Indicators({required this.farmId, required this.lines});

  final String farmId;
  final List<StockLine> lines;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final alerts = lines.where((line) => line.isBelowThreshold == true).length;
    final recent = ref.watch(
      feedExitsProvider((
        farmId: farmId,
        since: recentExitsSince(DateTime.now()),
        type: null,
      )),
    );

    final tiles = <Widget>[
      _Indicator(
        label: context.l10n.stocksItemsCount,
        value: '${lines.length}',
      ),
      _Indicator(
        label: context.l10n.stocksAlertsCount,
        value: '$alerts',
        alert: alerts > 0,
      ),
      _Indicator(
        label: context.l10n.stocksRecentExitsCount,
        // Une relecture garde le dernier compte : apres une saisie, la page
        // relit tout, et le chiffre ne devient pas « Inconnu » pour autant.
        // Illisible n'est pas zero : « Inconnu » dit qu'on ne sait pas.
        value: switch (recent) {
          AsyncError() => context.l10n.invUnknown,
          AsyncValue(:final value?) => '${value.length}',
          _ => context.l10n.commonLoading,
        },
      ),
    ];

    return Row(
      children: <Widget>[
        for (final (i, tile) in tiles.indexed) ...<Widget>[
          if (i > 0) const SizedBox(width: WoussonSpacing.md),
          Expanded(child: tile),
        ],
      ],
    );
  }
}

class _Indicator extends StatelessWidget {
  const _Indicator({
    required this.label,
    required this.value,
    this.alert = false,
  });

  final String label;
  final String value;

  /// Une alerte de stock se lit en rouge ; zero alerte reste neutre.
  final bool alert;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return WoussonCard(
      emphasis: alert ? WoussonCardEmphasis.alert : WoussonCardEmphasis.neutral,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(
            label,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall?.copyWith(
              color: WoussonColors.textMuted,
            ),
          ),
          const SizedBox(height: WoussonSpacing.xs),
          Text(
            value,
            style: theme.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w600,
              color: alert
                  ? WoussonColors.redAccent
                  : WoussonColors.bluePrimary,
            ),
          ),
        ],
      ),
    );
  }
}

/// Filtres, tableau et pagination.
class _InventoryBlock extends StatelessWidget {
  const _InventoryBlock({
    required this.lines,
    required this.visible,
    required this.farmId,
    required this.canWrite,
    required this.compact,
    required this.selectedId,
    required this.controller,
    required this.query,
    required this.category,
    required this.state,
    required this.sortBy,
    required this.ascending,
    required this.page,
    required this.pageSize,
    required this.onQuery,
    required this.onCategory,
    required this.onState,
    required this.onSort,
    required this.onPage,
    required this.onPageSize,
    required this.onClearFilters,
    required this.onSelect,
  });

  final List<StockLine> lines;
  final List<StockLine> visible;
  final String farmId;
  final bool canWrite;

  /// Presentation telephone : filtres derriere un bouton, une ligne
  /// repliee par article.
  final bool compact;

  final String? selectedId;
  final TextEditingController controller;
  final String query;
  final InventoryCategory? category;
  final _StockState state;
  final _SortBy sortBy;
  final bool ascending;
  final int page;
  final int pageSize;
  final ValueChanged<String> onQuery;
  final ValueChanged<InventoryCategory?> onCategory;
  final ValueChanged<_StockState> onState;
  final ValueChanged<_SortBy> onSort;
  final ValueChanged<int> onPage;
  final ValueChanged<int> onPageSize;
  final VoidCallback onClearFilters;
  final ValueChanged<InventoryItem> onSelect;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;

    final pageCount = visible.isEmpty ? 1 : (visible.length / pageSize).ceil();
    final current = page.clamp(0, pageCount - 1);
    final start = current * pageSize;
    final shown = visible.skip(start).take(pageSize).toList(growable: false);

    if (lines.isEmpty) {
      return StockCard(
        child: Padding(
          padding: const EdgeInsets.all(WoussonSpacing.xl),
          child: Column(
            children: <Widget>[
              Text(
                l.invNoItemTitle,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: WoussonSpacing.xs),
              Text(
                l.invNoItemDescription,
                textAlign: TextAlign.center,
                style: Theme.of(
                  context,
                ).textTheme.bodySmall?.copyWith(color: WoussonColors.textMuted),
              ),
            ],
          ),
        ),
      );
    }

    return StockCard(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final wide = !compact && constraints.maxWidth >= _minimumTableWidth;
          // Les boutons gardent leur libelle s'il reste la place ; sinon,
          // deux icones a infobulle.
          final labelled = constraints.maxWidth >= _labelledActionsWidth;

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              _FilterBar(
                lines: lines,
                controller: controller,
                query: query,
                category: category,
                state: state,
                compact: compact,
                onQuery: onQuery,
                onCategory: onCategory,
                onState: onState,
              ),
              if (wide)
                _TableHeader(
                  sortBy: sortBy,
                  ascending: ascending,
                  onSort: onSort,
                  canWrite: canWrite,
                  labelled: labelled,
                )
              else
                const Divider(height: 1),
              if (shown.isEmpty)
                _NoMatch(onClear: onClearFilters)
              else
                for (final line in shown)
                  wide
                      ? _StockRow(
                          line: line,
                          farmId: farmId,
                          canWrite: canWrite,
                          labelled: labelled,
                          selected: line.item.id == selectedId,
                          onSelect: () => onSelect(line.item),
                        )
                      : _StockBlock(
                          line: line,
                          selected: line.item.id == selectedId,
                          onSelect: () => onSelect(line.item),
                        ),
              const SizedBox(height: WoussonSpacing.sm),
              StockPagination(
                summary: shown.isEmpty
                    ? l.invNoneShown(visible.length)
                    : visible.length > 1
                    ? l.invShowingMany(
                        start + 1,
                        start + shown.length,
                        visible.length,
                      )
                    : l.invShowingOne(
                        start + 1,
                        start + shown.length,
                        visible.length,
                      ),
                page: current,
                pageCount: pageCount,
                pageSize: pageSize,
                onPage: onPage,
                onPageSize: onPageSize,
              ),
            ],
          );
        },
      ),
    );
  }
}

const double _dropdownWidth = 176;

/// Recherche, categorie, etat.
///
/// DEUX BARRES, LES MEMES FILTRES. Sur telephone, trois commandes cote a
/// cote ne tiennent pas : la recherche garde la ligne, et le reste part
/// derriere un bouton. Les valeurs, elles, restent celles de l'ecran,
/// une seule source, deux presentations.
///
/// LE COMMUTATEUR EST RESERVE A LA BARRE LARGE. Sur telephone, il dirait
/// une deuxieme fois ce que la liste « Etat » dit deja.
class _FilterBar extends StatelessWidget {
  const _FilterBar({
    required this.lines,
    required this.controller,
    required this.query,
    required this.category,
    required this.state,
    required this.compact,
    required this.onQuery,
    required this.onCategory,
    required this.onState,
  });

  final List<StockLine> lines;
  final TextEditingController controller;
  final String query;
  final InventoryCategory? category;
  final _StockState state;

  /// Presentation telephone : la recherche, puis un bouton de filtres.
  final bool compact;

  final ValueChanged<String> onQuery;
  final ValueChanged<InventoryCategory?> onCategory;
  final ValueChanged<_StockState> onState;

  /// Nombre de filtres poses. Sert a signaler le bouton.
  int get _active =>
      (category == null ? 0 : 1) + (state == _StockState.all ? 0 : 1);

  Widget _search(BuildContext context) => WoussonTextField.search(
    label: context.l10n.invSearch,
    controller: controller,
    suffix: query.isEmpty
        ? null
        : IconButton(
            icon: const Icon(Icons.close, size: 20),
            tooltip: context.l10n.invClearSearch,
            onPressed: () {
              controller.clear();
              onQuery('');
            },
          ),
    onChanged: onQuery,
  );

  @override
  Widget build(BuildContext context) {
    // Les categories REELLEMENT tenues. Proposer les six de l'enum
    // afficherait quatre choix qui ne rendent jamais rien.
    final present = <InventoryCategory>[
      for (final c in InventoryCategory.values)
        if (lines.any((line) => line.item.category == c)) c,
    ];

    if (compact) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(
          WoussonSpacing.lg,
          WoussonSpacing.md,
          WoussonSpacing.lg,
          WoussonSpacing.md,
        ),
        child: Row(
          children: <Widget>[
            Expanded(child: _search(context)),
            const SizedBox(width: WoussonSpacing.sm),
            IconButton(
              tooltip: context.l10n.invFilter,
              // Un point sur l'icone quand un filtre est pose : sinon une
              // liste filtree ressemble a une liste vide.
              icon: Badge(
                isLabelVisible: _active > 0,
                backgroundColor: WoussonColors.bluePrimary,
                label: Text('$_active'),
                child: const Icon(Icons.tune),
              ),
              onPressed: () => showModalBottomSheet<void>(
                context: context,
                isScrollControlled: true,
                builder: (_) => _FiltersSheet(
                  present: present,
                  category: category,
                  state: state,
                  onCategory: onCategory,
                  onState: onState,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        WoussonSpacing.lg,
        WoussonSpacing.md,
        WoussonSpacing.lg,
        WoussonSpacing.md,
      ),
      child: Wrap(
        spacing: WoussonSpacing.md,
        runSpacing: WoussonSpacing.sm,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: <Widget>[
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 360, minWidth: 220),
            child: _search(context),
          ),
          SizedBox(
            width: _dropdownWidth,
            child: DropdownButtonFormField<InventoryCategory?>(
              initialValue: category,
              // `isExpanded` : sans lui, « Sante animale » impose sa
              // largeur naturelle a la boite et deborde de la barre.
              isExpanded: true,
              decoration: InputDecoration(labelText: context.l10n.invCategory),
              items: <DropdownMenuItem<InventoryCategory?>>[
                DropdownMenuItem<InventoryCategory?>(
                  child: Text(context.l10n.invAll),
                ),
                for (final c in present)
                  DropdownMenuItem<InventoryCategory?>(
                    value: c,
                    child: Text(c.labelIn(context.l10n)),
                  ),
              ],
              onChanged: onCategory,
            ),
          ),
          SizedBox(
            width: _dropdownWidth,
            child: DropdownButtonFormField<_StockState>(
              initialValue: state,
              isExpanded: true,
              decoration: InputDecoration(labelText: context.l10n.invState),
              items: <DropdownMenuItem<_StockState>>[
                for (final s in _StockState.values)
                  DropdownMenuItem<_StockState>(
                    value: s,
                    child: Text(s.labelIn(context.l10n)),
                  ),
              ],
              onChanged: (value) => onState(value ?? _StockState.all),
            ),
          ),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 280),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Switch(
                  value: state == _StockState.low,
                  onChanged: (on) =>
                      onState(on ? _StockState.low : _StockState.all),
                ),
                const SizedBox(width: WoussonSpacing.sm),
                Flexible(
                  child: Text(
                    context.l10n.invBelowOnly,
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Les filtres, sur telephone.
///
/// LES DEUX CHOIX VIVENT DANS L'ECRAN, pas ici : la feuille les repercute
/// aussitot. Garder une copie locale jusqu'a un bouton « Appliquer »
/// donnerait deux verites, celle qu'on lit derriere la feuille et celle
/// qu'on vient de toucher.
class _FiltersSheet extends StatelessWidget {
  const _FiltersSheet({
    required this.present,
    required this.category,
    required this.state,
    required this.onCategory,
    required this.onState,
  });

  final List<InventoryCategory> present;
  final InventoryCategory? category;
  final _StockState state;
  final ValueChanged<InventoryCategory?> onCategory;
  final ValueChanged<_StockState> onState;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    Widget title(String label) => Padding(
      padding: const EdgeInsets.only(bottom: WoussonSpacing.sm),
      child: Text(label, style: theme.textTheme.titleSmall),
    );

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(WoussonSpacing.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              context.l10n.invFilterTitle,
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: WoussonSpacing.lg),

            title(context.l10n.invCategory),
            Wrap(
              spacing: WoussonSpacing.sm,
              runSpacing: WoussonSpacing.sm,
              children: <Widget>[
                ChoiceChip(
                  label: Text(context.l10n.invAll),
                  selected: category == null,
                  onSelected: (_) => onCategory(null),
                ),
                for (final c in present)
                  ChoiceChip(
                    label: Text(c.labelIn(context.l10n)),
                    selected: category == c,
                    onSelected: (on) => onCategory(on ? c : null),
                  ),
              ],
            ),
            const SizedBox(height: WoussonSpacing.lg),

            title(context.l10n.invState),
            Wrap(
              spacing: WoussonSpacing.sm,
              runSpacing: WoussonSpacing.sm,
              children: <Widget>[
                for (final s in _StockState.values)
                  ChoiceChip(
                    label: Text(s.labelIn(context.l10n)),
                    selected: state == s,
                    onSelected: (_) => onState(s),
                  ),
              ],
            ),
            const SizedBox(height: WoussonSpacing.xl),

            // L'UN SOUS L'AUTRE, comme dans les autres feuilles. Cote a
            // cote, les deux libelles ne tiennent pas sur 360 px des que
            // l'utilisateur grossit le texte.
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: () {
                  onCategory(null);
                  onState(_StockState.all);
                },
                child: Text(context.l10n.invClearAll),
              ),
            ),
            const SizedBox(height: WoussonSpacing.sm),
            WoussonButton.primary(
              label: context.l10n.invSeeItems,
              expanded: true,
              onPressed: () => Navigator.of(context).pop(),
            ),
          ],
        ),
      ),
    );
  }
}

/// Parts de largeur partagees par l'en-tete et les lignes.
const int _nameFlex = 5;
const int _categoryFlex = 4;
const int _quantityFlex = 4;
const int _thresholdFlex = 3;
const int _stateFlex = 4;

/// Colonne Actions : deux boutons a libelle et le menu, ou deux icones.
const double _labelledActionsColumn = 320;
const double _iconActionsColumn = 152;

/// En dessous, les colonnes cedent la place a une ligne repliee.
const double _minimumTableWidth = 560;

/// A partir de cette largeur de tableau, Entree et Sortie gardent leur mot.
const double _labelledActionsWidth = 900;

/// Hauteur d'une ligne : un bouton et sa marge, pas plus.
const double _rowHeight = 60;

/// Retrait des lignes dans la carte : la bordure d'une ligne choisie ne
/// colle pas au bord.
const double _rowInset = WoussonSpacing.sm;

class _TableHeader extends StatelessWidget {
  const _TableHeader({
    required this.sortBy,
    required this.ascending,
    required this.onSort,
    required this.canWrite,
    required this.labelled,
  });

  final _SortBy sortBy;
  final bool ascending;
  final ValueChanged<_SortBy> onSort;
  final bool canWrite;
  final bool labelled;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.labelLarge?.copyWith(
      color: WoussonColors.neutralInk,
      fontWeight: FontWeight.w600,
    );

    return Container(
      decoration: const BoxDecoration(
        border: Border(
          top: BorderSide(color: WoussonColors.border),
          bottom: BorderSide(color: WoussonColors.border),
        ),
      ),
      padding: const EdgeInsets.symmetric(
        horizontal: _rowInset + WoussonSpacing.md,
        vertical: WoussonSpacing.md,
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            flex: _nameFlex,
            child: _SortableLabel(
              label: context.l10n.invArticle,
              active: sortBy == _SortBy.name,
              ascending: ascending,
              onTap: () => onSort(_SortBy.name),
              style: style,
            ),
          ),
          _HeaderCell(
            context.l10n.invCategory,
            flex: _categoryFlex,
            style: style,
          ),
          Expanded(
            flex: _quantityFlex,
            child: _SortableLabel(
              label: context.l10n.invCurrentStock,
              active: sortBy == _SortBy.quantity,
              ascending: ascending,
              onTap: () => onSort(_SortBy.quantity),
              style: style,
            ),
          ),
          _HeaderCell(
            context.l10n.invAlertThreshold,
            flex: _thresholdFlex,
            style: style,
          ),
          _HeaderCell(context.l10n.invState, flex: _stateFlex, style: style),
          if (canWrite)
            SizedBox(
              width: labelled ? _labelledActionsColumn : _iconActionsColumn,
              child: Text(
                context.l10n.invActions,
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.end,
                style: style,
              ),
            ),
        ],
      ),
    );
  }
}

/// Un en-tete de colonne. Il se raccourcit, il ne passe jamais a la ligne :
/// replie, il grandissait toute la bande et decalait la colonne.
class _HeaderCell extends StatelessWidget {
  const _HeaderCell(this.label, {required this.flex, required this.style});

  final String label;
  final int flex;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      flex: flex,
      child: Text(
        label,
        maxLines: 1,
        softWrap: false,
        overflow: TextOverflow.ellipsis,
        style: style,
      ),
    );
  }
}

class _SortableLabel extends StatelessWidget {
  const _SortableLabel({
    required this.label,
    required this.active,
    required this.ascending,
    required this.onTap,
    required this.style,
  });

  final String label;
  final bool active;
  final bool ascending;
  final VoidCallback onTap;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: style,
            ),
          ),
          const SizedBox(width: WoussonSpacing.xs),
          Icon(
            active
                ? (ascending ? Icons.arrow_upward : Icons.arrow_downward)
                : Icons.unfold_more,
            size: 14,
            color: active ? WoussonColors.bluePrimary : WoussonColors.textMuted,
          ),
        ],
      ),
    );
  }
}

/// Le cadre d'une ligne : bleu tres leger et bordure bleue quand elle est
/// choisie, un simple filet sinon.
BoxDecoration _rowDecoration({required bool selected}) => selected
    ? BoxDecoration(
        color: WoussonColors.blueLightest,
        borderRadius: WoussonRadius.controlBorder,
        border: Border.all(color: WoussonColors.bluePrimary, width: 1.5),
      )
    : const BoxDecoration(
        border: Border(bottom: BorderSide(color: WoussonColors.border)),
      );

/// Un article sur une ligne.
class _StockRow extends StatelessWidget {
  const _StockRow({
    required this.line,
    required this.farmId,
    required this.canWrite,
    required this.labelled,
    required this.selected,
    required this.onSelect,
  });

  final StockLine line;
  final String farmId;
  final bool canWrite;
  final bool labelled;
  final bool selected;
  final VoidCallback onSelect;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final threshold = line.item.reorderThreshold;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: _rowInset),
      child: Semantics(
        selected: selected,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: onSelect,
            borderRadius: WoussonRadius.controlBorder,
            hoverColor: WoussonColors.background,
            child: Container(
              height: _rowHeight,
              decoration: _rowDecoration(selected: selected),
              padding: const EdgeInsets.symmetric(
                horizontal: WoussonSpacing.md,
              ),
              child: Row(
                children: <Widget>[
                  Expanded(
                    flex: _nameFlex,
                    child: Text(
                      line.item.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  Expanded(
                    flex: _categoryFlex,
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: WoussonBadge(
                        label: line.item.category.labelIn(context.l10n),
                        tone: WoussonBadgeTone.positive,
                      ),
                    ),
                  ),
                  Expanded(
                    flex: _quantityFlex,
                    child: _Quantity(line: line),
                  ),
                  Expanded(
                    flex: _thresholdFlex,
                    child: Text(
                      threshold == null
                          ? context.l10n.invNoThreshold
                          : '${formatStockAmount(threshold)} '
                                '${stockUnitLabel(line.item.unit, context.l10n)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: WoussonColors.textMuted,
                      ),
                    ),
                  ),
                  Expanded(
                    flex: _stateFlex,
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: _State(line: line),
                    ),
                  ),
                  if (canWrite)
                    SizedBox(
                      width: labelled
                          ? _labelledActionsColumn
                          : _iconActionsColumn,
                      child: _RowActions(
                        line: line,
                        farmId: farmId,
                        labelled: labelled,
                        onDetail: onSelect,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Un article sur un ecran etroit : nom, etat, stock.
class _StockBlock extends StatelessWidget {
  const _StockBlock({
    required this.line,
    required this.selected,
    required this.onSelect,
  });

  final StockLine line;
  final bool selected;
  final VoidCallback onSelect;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: _rowInset),
      child: Semantics(
        selected: selected,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: onSelect,
            borderRadius: WoussonRadius.controlBorder,
            child: Container(
              decoration: _rowDecoration(selected: selected),
              padding: const EdgeInsets.symmetric(
                horizontal: WoussonSpacing.sm,
                vertical: WoussonSpacing.sm,
              ),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          line.item.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(height: WoussonSpacing.xs),
                        _State(line: line),
                      ],
                    ),
                  ),
                  const SizedBox(width: WoussonSpacing.sm),
                  _Quantity(line: line, align: TextAlign.end),
                  const Icon(
                    Icons.chevron_right,
                    size: 20,
                    color: WoussonColors.textMuted,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Le niveau et son unite. C'est le chiffre qu'on vient lire.
class _Quantity extends StatelessWidget {
  const _Quantity({required this.line, this.align = TextAlign.start});

  final StockLine line;
  final TextAlign align;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final quantity = line.quantity;
    final low = line.isBelowThreshold ?? false;

    return Text.rich(
      TextSpan(
        children: <InlineSpan>[
          // Sans niveau, l'article n'a encore aucun mouvement : ni vide, ni
          // illisible.
          if (quantity == null)
            TextSpan(
              text: context.l10n.invNoEntryYet,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: WoussonColors.textMuted,
              ),
            )
          else ...<InlineSpan>[
            TextSpan(
              text: formatStockAmount(quantity),
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
                color: low
                    ? WoussonColors.redAccent
                    : WoussonColors.bluePrimary,
              ),
            ),
            TextSpan(
              text: ' ${stockUnitLabel(line.item.unit, context.l10n)}',
              style: theme.textTheme.bodySmall?.copyWith(
                color: low
                    ? WoussonColors.redAccent
                    : WoussonColors.bluePrimary,
              ),
            ),
          ],
        ],
      ),
      textAlign: align,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );
  }
}

/// L'etat d'un article, en trois cas : sans seuil, l'article n'est ni
/// normal ni en alerte.
class _State extends StatelessWidget {
  const _State({required this.line});

  final StockLine line;

  @override
  Widget build(BuildContext context) {
    // UN SEUIL SAISI N'EST PAS « SANS SEUIL ». Un article neuf n'a pas
    // encore de niveau : l'essai du 18 novembre y lisait « Sans seuil »
    // alors que le seuil venait d'etre saisi.
    if (line.item.reorderThreshold != null && line.quantity == null) {
      return WoussonBadge(
        label: context.l10n.invStateNoStockYet,
        tone: WoussonBadgeTone.pending,
      );
    }
    return switch (line.isBelowThreshold) {
      true => WoussonBadge(
        label: context.l10n.invStateLow,
        tone: WoussonBadgeTone.critical,
      ),
      false => WoussonBadge(
        label: context.l10n.invStateNormal,
        tone: WoussonBadgeTone.positive,
      ),
      null => WoussonBadge(
        label: context.l10n.invWithoutThreshold,
        tone: WoussonBadgeTone.pending,
      ),
    };
  }
}

/// Entree, Sortie, et le menu des autres gestes.
///
/// La sortie d'un aliment ouvre la feuille de sortie, consommation en tete.
class _RowActions extends ConsumerWidget {
  const _RowActions({
    required this.line,
    required this.farmId,
    required this.labelled,
    required this.onDetail,
  });

  final StockLine line;
  final String farmId;
  final bool labelled;
  final VoidCallback onDetail;

  void _move(BuildContext context, {required bool entry}) =>
      showMovementSheet(context, farmId: farmId, item: line.item, entry: entry);

  Future<void> _exit(BuildContext context, WidgetRef ref) async {
    if (line.item.category != InventoryCategory.feed) {
      _move(context, entry: false);
      return;
    }
    final lines = ref.read(stockProvider(farmId)).value ?? <StockLine>[line];
    final message = await showFeedExitSheet(
      context,
      farmId: farmId,
      lines: <StockLine>[
        for (final other in lines)
          if (other.item.category == InventoryCategory.feed) other,
      ],
      initialItemId: line.item.id,
    );
    if (message == null || !context.mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;

    // Un texte agrandi par l'utilisateur reduit les boutons au lieu de
    // les faire deborder de leur colonne.
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerRight,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (labelled) ...<Widget>[
            WoussonButton.primary(
              label: l.invEntry,
              icon: Icons.arrow_downward,
              onPressed: () => _move(context, entry: true),
            ),
            const SizedBox(width: WoussonSpacing.sm),
            WoussonButton.secondary(
              label: l.invExit,
              icon: Icons.arrow_upward,
              onPressed: () => _exit(context, ref),
            ),
          ] else ...<Widget>[
            IconButton.filled(
              tooltip: l.invEntry,
              icon: const Icon(Icons.arrow_downward, size: 20),
              onPressed: () => _move(context, entry: true),
            ),
            const SizedBox(width: WoussonSpacing.sm),
            IconButton.outlined(
              tooltip: l.invExit,
              icon: const Icon(Icons.arrow_upward, size: 20),
              onPressed: () => _exit(context, ref),
            ),
          ],
          PopupMenuButton<void>(
            tooltip: l.invActions,
            icon: const Icon(Icons.more_vert, color: WoussonColors.textMuted),
            itemBuilder: (context) => <PopupMenuEntry<void>>[
              PopupMenuItem<void>(onTap: onDetail, child: Text(l.stkSeeDetail)),
            ],
          ),
        ],
      ),
    );
  }
}

/// Aucun article ne repond aux filtres.
class _NoMatch extends StatelessWidget {
  const _NoMatch({required this.onClear});

  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.all(WoussonSpacing.xl),
      child: Column(
        children: <Widget>[
          Text(
            context.l10n.invNoMatch,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: WoussonColors.textMuted,
            ),
          ),
          const SizedBox(height: WoussonSpacing.sm),
          TextButton(
            onPressed: onClear,
            child: Text(context.l10n.invClearFilters),
          ),
        ],
      ),
    );
  }
}
