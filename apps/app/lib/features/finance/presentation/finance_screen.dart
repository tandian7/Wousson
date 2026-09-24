import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/wousson_colors.dart';
import '../../../app/theme/wousson_theme.dart';
import '../../../core/i18n/l10n.dart';
import '../../../shared/widgets/wousson_card.dart';
import '../../../shared/widgets/wousson_error_state.dart';
import '../../../shared/widgets/wousson_loader.dart';
import '../../farms/presentation/current_farm_guard.dart';
import '../../insights/domain/period_metrics.dart';
import '../../insights/presentation/insights_providers.dart';
import '../../insights/presentation/metric_widgets.dart';
import '../../insights/presentation/period_selector.dart';
import 'finance_providers.dart';

/// Finances du responsable : quatre chiffres, quatre portes.
///
/// CHAQUE INDICATEUR EST UNE PORTE, PAS UN CUL-DE-SAC. Un montant seul ne
/// se verifie pas : « 4 200 000 GNF de ventes » n'apprend rien tant qu'on
/// ne sait pas de quelles ventes il s'agit. Toucher la carte ouvre
/// l'historique qui compose le chiffre.
///
/// LES QUATRE DESTINATIONS EXISTAIENT DEJA. Ventes, Depenses et Creances
/// sont les ecrans du gestionnaire, lus ici sans leurs boutons d'ecriture
/// ces boutons se gouvernent a l'interieur des ecrans, sur
/// `finance.create`, que le responsable n'a pas. Rien n'est duplique pour
/// autant : c'est le meme ecran, avec un droit different.
///
/// LA MAILLE VIENT DU SELECTEUR PARTAGE. Jour, semaine, mois, annee
/// (ADR-010). Elle est commune a tout le produit : changer de maille ici
/// la change aussi pour la Production, ce qui est le comportement voulu,
/// on compare une periode, pas un ecran.
///
/// PLUSIEURS DEVISES SONT PLUSIEURS BLOCS, jamais un total. Additionner
/// des francs guineens et des euros produit un nombre qui n'existe pas.
/// Voir `docs/finance-billing.md`.
class FinanceScreen extends ConsumerWidget {
  const FinanceScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return CurrentFarmGuard(
      builder: (context, farmId) => _FinanceBody(farmId: farmId),
    );
  }
}

class _FinanceBody extends ConsumerWidget {
  const _FinanceBody({required this.farmId});

  final String farmId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final query = InsightsQuery(farmId, ref.watch(focusedWindowProvider));
    final metrics = ref.watch(financeMetricsProvider(query));

    return Column(
      children: <Widget>[
        const PeriodFilterBar(),
        Expanded(
          child: RefreshIndicator(
            // Le geste de rafraichissement est le seul moyen de revoir ce qu'un
            // autre appareil a saisi : l'application ne tient aucun miroir local
            // (ADR-008).
            onRefresh: () async {
              ref
                ..invalidate(financeMetricsProvider(query))
                ..invalidate(receivablesProvider(farmId));
              await ref.read(financeMetricsProvider(query).future);
            },
            child: ListView(
              padding: const EdgeInsets.all(WoussonSpacing.lg),
              children: <Widget>[
                metrics.when(
                  loading: () => const Padding(
                    padding: EdgeInsets.symmetric(vertical: WoussonSpacing.xl),
                    child: WoussonLoader.inline(),
                  ),
                  error: (error, _) => WoussonErrorState(
                    title: context.l10n.finUnavailableTitle,
                    description: context.l10n.finUnavailableDescription,
                    details: '$error',
                    onRetry: () =>
                        ref.invalidate(financeMetricsProvider(query)),
                  ),
                  data: (rows) => _Indicators(farmId: farmId, rows: rows),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// Les quatre indicateurs, une devise a la fois.
class _Indicators extends StatelessWidget {
  const _Indicators({required this.farmId, required this.rows});

  final String farmId;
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
            farmId: farmId,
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
    required this.farmId,
    required this.latest,
    required this.showCurrencyHeader,
  });

  final String farmId;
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
              color: WoussonColors.blueLight,
            ),
          ),
          const SizedBox(height: WoussonSpacing.sm),
        ],

        _IndicatorCard(
          label: context.l10n.finSales,
          value: formatAmount(latest.sales, latest.currency),
          icon: Icons.receipt_long_outlined,
          path: '/sales',
        ),
        const SizedBox(height: WoussonSpacing.md),

        _IndicatorCard(
          label: context.l10n.finExpenses,
          value: formatAmount(latest.expenses, latest.currency),
          icon: Icons.payments_outlined,
          path: '/expenses',
        ),
        const SizedBox(height: WoussonSpacing.md),

        _IndicatorCard(
          label: context.l10n.finMargin,
          value: formatAmount(latest.margin, latest.currency),
          // Une marge negative n'est pas une erreur d'affichage : elle se
          // lit en rouge pour qu'on la voie, jamais masquee ni ramenee a
          // zero.
          tone: latest.margin < 0 ? WoussonColors.redAccent : null,
          icon: Icons.trending_up_outlined,
          path: '/margins',
        ),
        const SizedBox(height: WoussonSpacing.md),

        _ReceivablesCard(farmId: farmId, currency: latest.currency),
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
      icon: Icons.request_quote_outlined,
      path: '/receivables',
    );
  }
}

/// Une carte cliquable : un chiffre, et ce qu'on trouve derriere.
class _IndicatorCard extends StatelessWidget {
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

  final IconData icon;
  final String path;
  final Color? tone;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return WoussonCard(
      onTap: () => context.go(path),
      child: Row(
        children: <Widget>[
          Icon(icon, color: WoussonColors.blueLight),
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
                    color: WoussonColors.blueLight,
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
                            ? WoussonColors.blueLight
                            : (tone ?? WoussonColors.bluePrimary),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const Icon(Icons.chevron_right, color: WoussonColors.blueLight),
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
        ).textTheme.bodySmall?.copyWith(color: WoussonColors.blueLight),
      ),
    );
  }
}
