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
import 'exit_history.dart';
import 'feed_exit_sheet.dart';
import 'inventory_providers.dart';
import 'item_detail_panel.dart';
import 'movement_sheet.dart';
import 'stock_format.dart';
import 'stock_pagination.dart';

/// Stocks : l'inventaire et l'historique des sorties, sur une page.
///
/// UNE PAGE, DEUX BLOCS (ADR-034). L'inventaire a gauche, les sorties
/// d'aliment a droite, de meme largeur sur un grand ecran, l'un sous
/// l'autre ailleurs. Avant, il fallait changer de page entre « sortir un
/// sac » et « voir ce qu'il reste ».
///
/// LE NIVEAU N'EST PAS STOCKE. Il vient de la vue `inventory_levels`, somme
/// des mouvements, meme regle que l'effectif du cheptel (ADR-003). Les deux
/// blocs lisent donc la meme table : une sortie enregistree relit les deux.
///
/// UNE LIGNE PAR ARTICLE. Une ferme tient couramment plusieurs dizaines de
/// references : l'ecran repond d'abord a « qu'est-ce qui est sous le
/// seuil », une question qui se lit en balayant une colonne.
///
/// LE DETAIL D'UN ARTICLE S'OUVRE EN FEUILLE. Voir `item_detail_panel.dart`.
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

/// Largeur de contenu a partir de laquelle les deux blocs tiennent cote a
/// cote, chacun avec ses colonnes.
const double _sideBySideWidth = 1100;

class _StocksPage extends ConsumerStatefulWidget {
  const _StocksPage({required this.farmId});

  final String farmId;

  @override
  ConsumerState<_StocksPage> createState() => _StocksPageState();
}

class _StocksPageState extends ConsumerState<_StocksPage> {
  final _searchController = TextEditingController();

  String _query = '';
  InventoryCategory? _category;
  _StockState _state = _StockState.all;
  _SortBy _sortBy = _SortBy.name;
  bool _ascending = true;

  int _page = 0;
  int _pageSize = 10;

  /// Ce que la derniere sortie a enregistre, dit en haut de la page.
  String? _confirmation;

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

          return RefreshIndicator(
            // Sans miroir local, c'est le seul moyen de revoir ce qu'un
            // autre appareil a saisi.
            onRefresh: () async {
              invalidateStock(ref, farmId);
              await ref.read(stockProvider(farmId).future);
            },
            child: LayoutBuilder(
              builder: (context, constraints) {
                final inventory = _InventoryBlock(
                  lines: lines,
                  visible: _visible(lines),
                  farmId: farmId,
                  canWrite: canWrite,
                  compact: compact,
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
                  onNewItem: () => showNewItemSheet(context, farmId: farmId),
                  onOpen: (item) =>
                      showItemDetailSheet(context, farmId: farmId, item: item),
                );

                final history = ExitHistoryBlock(
                  farmId: farmId,
                  lines: lines,
                  compact: compact,
                  onNewExit: canExit && feed.isNotEmpty
                      ? () => _newExit(feed)
                      : null,
                );

                final sideBySide =
                    constraints.maxWidth >=
                    _sideBySideWidth + WoussonSpacing.lg * 2;

                return ListView(
                  padding: const EdgeInsets.all(WoussonSpacing.lg),
                  children: <Widget>[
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
                          Expanded(child: inventory),
                          const SizedBox(width: WoussonSpacing.lg),
                          Expanded(child: history),
                        ],
                      )
                    else ...<Widget>[
                      inventory,
                      const SizedBox(height: WoussonSpacing.lg),
                      history,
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
        // Illisible n'est pas zero : « Inconnu » dit qu'on ne sait pas.
        value: switch (recent) {
          AsyncData(:final value) => '${value.length}',
          _ => context.l10n.invUnknown,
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

/// Bloc de gauche : titre, « + Article », filtres et tableau.
class _InventoryBlock extends StatelessWidget {
  const _InventoryBlock({
    required this.lines,
    required this.visible,
    required this.farmId,
    required this.canWrite,
    required this.compact,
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
    required this.onNewItem,
    required this.onOpen,
  });

  final List<StockLine> lines;
  final List<StockLine> visible;
  final String farmId;
  final bool canWrite;

  /// Presentation telephone : filtres derriere un bouton, une ligne
  /// repliee par article.
  final bool compact;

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
  final VoidCallback onNewItem;
  final ValueChanged<InventoryItem> onOpen;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;

    final pageCount = visible.isEmpty ? 1 : (visible.length / pageSize).ceil();
    final current = page.clamp(0, pageCount - 1);
    final start = current * pageSize;
    final shown = visible.skip(start).take(pageSize).toList(growable: false);

    return StockBlock(
      title: l.stocksInventoryTitle,
      subtitle: l.stocksInventorySubtitle,
      action: canWrite
          ? WoussonButton.primary(
              label: l.invArticle,
              icon: Icons.add,
              onPressed: onNewItem,
            )
          : null,
      child: lines.isEmpty
          ? Padding(
              padding: const EdgeInsets.all(WoussonSpacing.lg),
              child: Column(
                children: <Widget>[
                  Text(l.invNoItemTitle, textAlign: TextAlign.center),
                  const SizedBox(height: WoussonSpacing.xs),
                  Text(
                    l.invNoItemDescription,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: WoussonColors.textMuted,
                    ),
                  ),
                ],
              ),
            )
          : LayoutBuilder(
              builder: (context, constraints) {
                final wide =
                    !compact && constraints.maxWidth >= _minimumTableWidth;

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
                    const Divider(height: 1),
                    if (wide) ...<Widget>[
                      _TableHeader(
                        sortBy: sortBy,
                        ascending: ascending,
                        onSort: onSort,
                      ),
                      const Divider(height: 1),
                    ],
                    if (shown.isEmpty)
                      _NoMatch(onClear: onClearFilters)
                    else
                      for (final line in shown) ...<Widget>[
                        if (wide)
                          _StockRow(
                            line: line,
                            farmId: farmId,
                            canWrite: canWrite,
                            onOpen: () => onOpen(line.item),
                          )
                        else
                          _StockBlock(
                            line: line,
                            onOpen: () => onOpen(line.item),
                          ),
                        const Divider(height: 1),
                      ],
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
///
/// DES PARTS, PLUS DES LARGEURS FIXES. Le tableau vit dans une moitie
/// d'ecran a cote de l'historique (ADR-034) : des colonnes fixes n'y
/// tenaient plus, et le tableau se repliait en lignes sans colonnes.
const int _nameFlex = 5;
const int _categoryFlex = 4;
const int _quantityFlex = 4;
const int _thresholdFlex = 3;
const int _stateFlex = 4;
const double _actionsWidth = 48;

/// En dessous, les colonnes cedent la place a une ligne repliee.
const double _minimumTableWidth = 460;

/// Hauteur d'une ligne. Assez pour un pictogramme et une pastille, pas
/// plus : c'est ce plafond qui separe une liste dense d'une pile de cartes.
const double _rowHeight = 56;

class _TableHeader extends StatelessWidget {
  const _TableHeader({
    required this.sortBy,
    required this.ascending,
    required this.onSort,
  });

  final _SortBy sortBy;
  final bool ascending;
  final ValueChanged<_SortBy> onSort;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(
      context,
    ).textTheme.labelLarge?.copyWith(color: WoussonColors.neutralInk);

    return Container(
      color: WoussonColors.neutralPaper,
      padding: const EdgeInsets.symmetric(
        horizontal: WoussonSpacing.md,
        vertical: WoussonSpacing.sm,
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
            context.l10n.invThreshold,
            flex: _thresholdFlex,
            style: style,
          ),
          _HeaderCell(context.l10n.invState, flex: _stateFlex, style: style),
          // Une icone, pas un mot : « Actions » ne tient pas dans 48 px,
          // et la colonne ne porte qu'un menu.
          SizedBox(
            width: _actionsWidth,
            child: Tooltip(
              message: context.l10n.invActions,
              child: const Icon(
                Icons.more_horiz,
                size: 18,
                color: WoussonColors.neutralInk,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Un en-tete de colonne.
///
/// AUCUN EN-TETE NE PASSE A LA LIGNE. « Actions » coupe en deux grandissait
/// toute la bande et decalait la colonne d'une demi-hauteur : un en-tete se
/// raccourcit, il ne se replie pas.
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

/// Un article sur une ligne.
class _StockRow extends StatelessWidget {
  const _StockRow({
    required this.line,
    required this.farmId,
    required this.canWrite,
    required this.onOpen,
  });

  final StockLine line;
  final String farmId;
  final bool canWrite;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final threshold = line.item.reorderThreshold;

    return Material(
      color: WoussonColors.white,
      child: InkWell(
        onTap: onOpen,
        child: Container(
          height: _rowHeight,
          padding: const EdgeInsets.symmetric(horizontal: WoussonSpacing.md),
          child: Row(
            children: <Widget>[
              Expanded(
                flex: _nameFlex,
                child: Text(
                  line.item.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyMedium,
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
              SizedBox(
                width: _actionsWidth,
                child: canWrite
                    ? _RowActions(line: line, farmId: farmId)
                    : const SizedBox.shrink(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Un article sur un ecran etroit : nom, etat, stock.
class _StockBlock extends StatelessWidget {
  const _StockBlock({required this.line, required this.onOpen});

  final StockLine line;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Material(
      color: WoussonColors.white,
      child: InkWell(
        onTap: onOpen,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: WoussonSpacing.md,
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
                      style: theme.textTheme.bodyMedium,
                    ),
                    const SizedBox(height: WoussonSpacing.xs),
                    _State(line: line),
                  ],
                ),
              ),
              const SizedBox(width: WoussonSpacing.sm),
              _Quantity(line: line, align: TextAlign.end),
            ],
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
          TextSpan(
            // Un stock pas encore lu n'est pas un stock vide.
            text: quantity == null
                ? context.l10n.invUnknown
                : formatStockAmount(quantity),
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w600,
              color: low ? WoussonColors.redAccent : WoussonColors.bluePrimary,
            ),
          ),
          TextSpan(
            text: ' ${stockUnitLabel(line.item.unit, context.l10n)}',
            style: theme.textTheme.bodySmall?.copyWith(
              color: WoussonColors.textMuted,
            ),
          ),
        ],
      ),
      textAlign: align,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );
  }
}

/// L'etat d'un article, en trois cas.
///
/// TROIS CAS, PAS DEUX. Sans seuil, l'article n'est ni normal ni en alerte :
/// personne n'a dit a partir de quand il manque.
class _State extends StatelessWidget {
  const _State({required this.line});

  final StockLine line;

  @override
  Widget build(BuildContext context) {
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

/// Le raccourci de saisie, replie dans un menu.
class _RowActions extends StatelessWidget {
  const _RowActions({required this.line, required this.farmId});

  final StockLine line;
  final String farmId;

  @override
  Widget build(BuildContext context) {
    // UN ENFANT, PAS `icon`. La variante `icon` construit un `IconButton`,
    // dont la taille minimale de 48 px imposerait sa hauteur a la ligne.
    return PopupMenuButton<bool>(
      tooltip: context.l10n.invStockMovement,
      padding: EdgeInsets.zero,
      onSelected: (entry) => showMovementSheet(
        context,
        farmId: farmId,
        item: line.item,
        entry: entry,
      ),
      itemBuilder: (context) => <PopupMenuEntry<bool>>[
        PopupMenuItem<bool>(value: true, child: Text(context.l10n.invEntry)),
        PopupMenuItem<bool>(value: false, child: Text(context.l10n.invExit)),
      ],
      child: const SizedBox(
        height: WoussonTheme.minimumTouchTarget,
        width: _actionsWidth,
        child: Align(
          alignment: Alignment.centerRight,
          child: Icon(
            Icons.more_vert,
            size: 18,
            color: WoussonColors.textMuted,
          ),
        ),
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
