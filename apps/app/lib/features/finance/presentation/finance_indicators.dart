import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/wousson_colors.dart';
import '../../../app/theme/wousson_theme.dart';
import '../../../core/i18n/l10n.dart';
import '../../../shared/widgets/wousson_card.dart';
import '../../../shared/widgets/wousson_error_state.dart';
import '../../../shared/widgets/wousson_icon.dart';
import '../../../shared/widgets/wousson_loader.dart';
import '../../insights/domain/period.dart';
import '../../insights/domain/period_metrics.dart';
import '../../insights/presentation/insights_providers.dart';
import '../../insights/presentation/metric_widgets.dart';
import 'finance_providers.dart';

/// L'argent du mois en cours, sur l'accueil du responsable (ADR-032).
///
/// CHAQUE INDICATEUR EST UNE PORTE. Un montant seul ne se verifie pas :
/// toucher la carte ouvre la liste qui compose le chiffre, sur le mois en
/// cours, celui que la carte affiche.
///
/// PLUSIEURS DEVISES SONT PLUSIEURS BLOCS, jamais un total. Additionner
/// des francs guineens et des euros produit un nombre qui n'existe pas.
/// Voir `docs/finance-billing.md`.
class FinanceIndicators extends ConsumerWidget {
  const FinanceIndicators({required this.farmId, super.key});

  final String farmId;

  /// Ce que lit ce bloc : a invalider pour le relire.
  static InsightsQuery queryFor(String farmId) => InsightsQuery(
    farmId,
    PeriodWindow.single(PeriodFocus.current(PeriodGrain.month)),
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final query = queryFor(farmId);

    return ref
        .watch(financeMetricsProvider(query))
        .when(
          loading: () => const Padding(
            padding: EdgeInsets.symmetric(vertical: WoussonSpacing.xl),
            child: WoussonLoader.inline(),
          ),
          error: (error, _) => WoussonErrorState(
            title: context.l10n.finUnavailableTitle,
            description: context.l10n.finUnavailableDescription,
            details: '$error',
            onRetry: () => ref.invalidate(financeMetricsProvider(query)),
          ),
          data: (rows) => _Indicators(query: query, rows: rows),
        );
  }
}

/// Ouvre une liste sur le mois en cours, la periode que montrent les
/// cartes, quelle que soit celle choisie ailleurs auparavant.
void _open(BuildContext context, WidgetRef ref, String path) {
  ref.read(selectedPeriodProvider.notifier).reset();
  context.go(path);
}

/// Les quatre indicateurs, une devise a la fois.
class _Indicators extends StatelessWidget {
  const _Indicators({required this.query, required this.rows});

  final InsightsQuery query;
  final List<FinanceMetrics> rows;

  @override
  Widget build(BuildContext context) {
    // Une ferme qui n'a ni vendu ni depense n'a aucune devise : la
    // fonction PostgreSQL ne croise que les monnaies reellement employees.
    if (rows.isEmpty) return const _EmptyFinance();

    final currencies = <String>{for (final row in rows) row.currency}.toList()
      ..sort();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        for (final currency in currencies) ...<Widget>[
          _CurrencyBlock(
            query: query,
            latest: rows.lastWhere((row) => row.currency == currency),
            showCurrencyHeader: currencies.length > 1,
          ),
          const SizedBox(height: WoussonSpacing.lg),
        ],
      ],
    );
  }
}

class _CurrencyBlock extends StatelessWidget {
  const _CurrencyBlock({
    required this.query,
    required this.latest,
    required this.showCurrencyHeader,
  });

  final InsightsQuery query;
  final FinanceMetrics latest;
  final bool showCurrencyHeader;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        if (showCurrencyHeader) ...<Widget>[
          Text(
            latest.currency.toUpperCase(),
            style: theme.textTheme.labelSmall?.copyWith(
              color: WoussonColors.textMuted,
            ),
          ),
          const SizedBox(height: WoussonSpacing.sm),
        ],

        _IndicatorCard(
          label: context.l10n.finSales,
          value: formatAmount(latest.sales, latest.currency),
          icon: WoussonGlyph.ventes,
          path: '/sales',
        ),
        const SizedBox(height: WoussonSpacing.md),

        // Charges, pour que Ventes - Charges = Marge (ADR-045). Les depenses
        // payees vivent dans l'ecran Depenses.
        _IndicatorCard(
          label: context.l10n.finCharges,
          value: formatAmount(latest.sales - latest.margin, latest.currency),
          icon: WoussonGlyph.depenses,
          path: '/margins',
        ),
        const SizedBox(height: WoussonSpacing.md),

        _IndicatorCard(
          label: context.l10n.finMargin,
          value: formatAmount(latest.margin, latest.currency),
          // Une marge negative n'est pas une erreur d'affichage : elle se
          // lit en rouge pour qu'on la voie, jamais masquee ni ramenee a
          // zero.
          tone: latest.margin < 0 ? WoussonColors.redAccent : null,
          icon: WoussonGlyph.marge,
          path: '/margins',
        ),
        const SizedBox(height: WoussonSpacing.md),

        _ReceivablesCard(farmId: query.farmId, currency: latest.currency),
        const SizedBox(height: WoussonSpacing.md),

        _CostPerTrayCard(query: query, currency: latest.currency),
      ],
    );
  }
}

/// Creances : un ETAT, pas un flux de periode.
///
/// Ce qui reste du ne depend pas de la maille choisie. Une facture impayee
/// de mars est toujours impayee en juin, et l'afficher « du mois »
/// laisserait croire qu'elle s'efface avec le calendrier. Elle se lit donc
/// sur `sale_balances`, hors periode, comme le stock disponible sur
/// l'ecran d'indicateurs.
class _ReceivablesCard extends ConsumerWidget {
  const _ReceivablesCard({required this.farmId, required this.currency});

  final String farmId;
  final String currency;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final outstanding = ref
        .watch(receivablesProvider(farmId))
        .value
        ?.where((balance) => balance.currency == currency)
        .fold<double>(0, (total, balance) => total + balance.outstanding);

    return _IndicatorCard(
      // « TOTAL DU » fait partie du NOM de l'indicateur, ce n'est pas une
      // note explicative. Les trois autres cartes portent un montant de
      // periode ; celle-ci porte un etat. Sans ce mot, « Creances 4 200 000 »
      // se lit comme « du mois », ce qui est faux, et c'est le genre de
      // faux qu'aucun ecran ne rattrape ensuite.
      label: context.l10n.finReceivablesTotal,
      value: outstanding == null ? null : formatAmount(outstanding, currency),
      tone: (outstanding ?? 0) > 0 ? WoussonColors.redAccent : null,
      icon: WoussonGlyph.creances,
      path: '/receivables',
    );
  }
}

/// Une carte cliquable : un chiffre, et ce qu'on trouve derriere.
class _IndicatorCard extends ConsumerWidget {
  const _IndicatorCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.path,
    this.tone,
  });

  /// Le libelle porte a lui seul ce que le chiffre designe.
  ///
  /// La carte portait aussi une ligne « Ce mois-ci, historique detaille
  /// des ventes ». Elle a ete retiree : la periode est deja choisie au
  /// selecteur, juste au-dessus, et annoncer qu'une carte cliquable mene a
  /// un detail decrit le chevron plutot que la donnee. Quatre cartes, ce
  /// sont quatre lignes de bruit.
  final String label;

  /// `null` affiche «, ». Une donnee absente n'est pas un zero.
  final String? value;

  final WoussonGlyph icon;
  final String path;
  final Color? tone;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);

    return WoussonCard(
      onTap: () => _open(context, ref, path),
      child: Row(
        children: <Widget>[
          WoussonIcon(icon, color: WoussonColors.textMuted),
          const SizedBox(width: WoussonSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: WoussonColors.textMuted,
                  ),
                ),
                const SizedBox(height: WoussonSpacing.xs),
                // UN MONTANT TIENT SUR UNE LIGNE. « 4 200 000 GNF » passait
                // a la ligne dans la largeur restante entre l'icone et le
                // chevron, et une carte d'indicateur devenait deux lignes
                // de chiffres coupees au milieu d'un nombre.
                //
                // Il RETRECIT plutot que de se couper : sur un montant,
                // une ellipse est pire que rien, on croit lire un chiffre
                // et on en lit un autre.
                Align(
                  alignment: Alignment.centerLeft,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      value ?? context.l10n.metricNotComputed,
                      maxLines: 1,
                      softWrap: false,
                      style: theme.textTheme.headlineSmall?.copyWith(
                        color: value == null
                            ? WoussonColors.textMuted
                            : (tone ?? WoussonColors.bluePrimary),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const Icon(Icons.chevron_right, color: WoussonColors.textMuted),
        ],
      ),
    );
  }
}

class _EmptyFinance extends StatelessWidget {
  const _EmptyFinance();

  @override
  Widget build(BuildContext context) {
    return WoussonCard(
      title: context.l10n.finNoMovementTitle,
      subtitle: context.l10n.finNoEntryYet,
      child: Text(
        context.l10n.finFiguresWillAppear,
        style: Theme.of(
          context,
        ).textTheme.bodySmall?.copyWith(color: WoussonColors.textMuted),
      ),
    );
  }
}

/// Le cout d'une alveole sur la periode, dans cette devise. Il ouvre les
/// marges, ou il se lit mois par mois.
class _CostPerTrayCard extends ConsumerWidget {
  const _CostPerTrayCard({required this.query, required this.currency});

  final InsightsQuery query;
  final String currency;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cost = ref
        .watch(productionCostProvider(query))
        .value
        ?.where((row) => row.currency == currency)
        .lastOrNull
        ?.costPerTray;

    return _IndicatorCard(
      label: context.l10n.moneyCostPerTray,
      value: cost == null ? null : formatAmount(cost, currency),
      icon: WoussonGlyph.coutAlveole,
      path: '/margins',
    );
  }
}
