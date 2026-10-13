import 'package:flutter/material.dart';

import '../../../app/theme/wousson_colors.dart';
import '../../../app/theme/wousson_theme.dart';
import '../../../core/i18n/l10n.dart';

/// Le pied d'un tableau de la page Stocks : ce qui est affiche, et de quoi
/// changer de page. Partage par l'inventaire et l'historique des sorties.
class StockPagination extends StatelessWidget {
  const StockPagination({
    required this.summary,
    required this.page,
    required this.pageCount,
    required this.pageSize,
    required this.onPage,
    required this.onPageSize,
    super.key,
  });

  /// « Affichage de 1 a 10 sur 30 articles ».
  final String summary;
  final int page;
  final int pageCount;
  final int pageSize;
  final ValueChanged<int> onPage;
  final ValueChanged<int> onPageSize;

  static const List<int> sizes = <int>[10, 25, 50, 100];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      color: WoussonColors.neutralPaper,
      padding: const EdgeInsets.only(
        left: WoussonSpacing.md,
        right: WoussonSpacing.sm,
      ),
      child: Wrap(
        spacing: WoussonSpacing.md,
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: <Widget>[
          Text(
            summary,
            style: theme.textTheme.bodySmall?.copyWith(
              color: WoussonColors.textMuted,
            ),
          ),
          // Les deux groupes se separent plutot que de deborder : sur un
          // telephone, le choix de taille passe sous les fleches.
          Wrap(
            spacing: WoussonSpacing.sm,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  IconButton(
                    icon: const Icon(Icons.chevron_left),
                    visualDensity: VisualDensity.compact,
                    tooltip: context.l10n.invPreviousPage,
                    onPressed: page == 0 ? null : () => onPage(page - 1),
                  ),
                  Text(
                    '${page + 1} / $pageCount',
                    style: theme.textTheme.bodySmall,
                  ),
                  IconButton(
                    icon: const Icon(Icons.chevron_right),
                    visualDensity: VisualDensity.compact,
                    tooltip: context.l10n.invNextPage,
                    onPressed: page >= pageCount - 1
                        ? null
                        : () => onPage(page + 1),
                  ),
                ],
              ),
              DropdownButton<int>(
                value: pageSize,
                underline: const SizedBox.shrink(),
                style: theme.textTheme.bodySmall,
                items: <DropdownMenuItem<int>>[
                  for (final size in sizes)
                    DropdownMenuItem<int>(
                      value: size,
                      child: Text(context.l10n.invPerPage(size)),
                    ),
                ],
                onChanged: (value) => onPageSize(value ?? sizes.first),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Un bloc de la page Stocks : titre et bouton d'action alignes en haut,
/// puis le contenu, sur une carte blanche a bordure fine.
class StockBlock extends StatelessWidget {
  const StockBlock({
    required this.title,
    required this.child,
    this.subtitle,
    this.action,
    super.key,
  });

  final String title;
  final String? subtitle;

  /// « + Article », « + Sortie ». Absent sans la permission.
  final Widget? action;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      decoration: const BoxDecoration(
        color: WoussonColors.white,
        borderRadius: WoussonRadius.cardBorder,
        border: Border.fromBorderSide(BorderSide(color: WoussonColors.border)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(
              WoussonSpacing.md,
              WoussonSpacing.md,
              WoussonSpacing.md,
              0,
            ),
            child: ConstrainedBox(
              // La meme hauteur d'en-tete des deux cotes : les titres et
              // les boutons s'alignent, que le bloc ait un sous-titre ou
              // non.
              constraints: const BoxConstraints(
                minHeight: WoussonTheme.controlHeight,
              ),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(title, style: theme.textTheme.titleMedium),
                        if (subtitle != null)
                          Text(
                            subtitle!,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: WoussonColors.textMuted,
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (action != null) ...<Widget>[
                    const SizedBox(width: WoussonSpacing.sm),
                    action!,
                  ],
                ],
              ),
            ),
          ),
          child,
        ],
      ),
    );
  }
}
