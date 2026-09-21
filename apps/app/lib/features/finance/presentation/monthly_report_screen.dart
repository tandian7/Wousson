import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../app/theme/wousson_colors.dart';
import '../../../app/theme/wousson_theme.dart';
import '../../../core/errors/user_message.dart';
import '../../../core/permissions/permissions.dart';
import '../../../shared/widgets/wousson_badge.dart';
import '../../../shared/widgets/wousson_button.dart';
import '../../../shared/widgets/wousson_card.dart';
import '../../../shared/widgets/wousson_error_state.dart';
import '../../../shared/widgets/wousson_loader.dart';
import '../../../shared/widgets/wousson_notification.dart';
import '../../farms/presentation/current_farm_guard.dart';
import '../../insights/domain/period.dart';
import '../../insights/domain/period_metrics.dart';
import '../../insights/presentation/insights_providers.dart';
import '../../insights/presentation/metric_widgets.dart';
import '../../livestock/domain/livestock_category.dart';
import '../domain/finance.dart';
import '../domain/period_closure.dart';
import 'finance_providers.dart';

/// Bilan mensuel du responsable, et le geste qui l'arrete (ADR-016).
///
/// UN MOIS, PAS UNE FENETRE. Le reste du produit se lit au selecteur de
/// maille partage -- jour, mois, annee sur douze periodes. Ici on regarde
/// UN mois et on decide de lui : melanger les deux ferait cloturer « la
/// periode affichee », ce qui ne veut rien dire quand elle en compte douze.
///
/// TROIS LECTURES, TROIS ECHECS SEPARES. Les agregats donnent les totaux,
/// la liste des ecritures donne le detail par categorie et les brouillons,
/// le calendrier donne l'etat du mois. Un detail illisible ne doit pas
/// emporter la marge, qui, elle, se lit.
///
/// AUCUN CALCUL DE TOTAL ICI. Ventes, depenses, marge et cout par alveole
/// viennent de PostgreSQL (ADR-010). Ce que l'ecran compte lui-meme -- la
/// repartition par categorie, le nombre de brouillons -- ne rentre dans
/// aucun agregat officiel et ne peut donc pas en diverger.
class MonthlyReportScreen extends ConsumerWidget {
  const MonthlyReportScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return CurrentFarmGuard(
      builder: (context, farmId) => _ReportBody(farmId: farmId),
    );
  }
}

class _ReportBody extends ConsumerWidget {
  const _ReportBody({required this.farmId});

  final String farmId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final month = ref.watch(selectedReportMonthProvider);
    final query = MonthQuery(farmId, month);

    // Une fenetre d'un seul mois : les fonctions d'agregat rendent alors
    // une ligne par devise, et rien d'autre.
    final window = PeriodWindow(
      grain: PeriodGrain.month,
      from: DateTime(month.year, month.month),
      to: DateTime(month.year, month.month + 1, 0),
    );
    final insights = InsightsQuery(farmId, window);

    final finance = ref.watch(financeMetricsProvider(insights));
    final closures = ref.watch(periodClosuresProvider(farmId));

    return RefreshIndicator(
      onRefresh: () async {
        ref
          ..invalidate(financeMetricsProvider(insights))
          ..invalidate(productionCostProvider(insights))
          ..invalidate(monthExpensesProvider(query))
          ..invalidate(monthSalesProvider(query))
          ..invalidate(periodClosuresProvider(farmId));
        await ref.read(financeMetricsProvider(insights).future);
      },
      child: ListView(
        padding: const EdgeInsets.all(WoussonSpacing.lg),
        children: <Widget>[
          const _MonthNavigator(),
          const SizedBox(height: WoussonSpacing.md),

          closures.when(
            loading: () => const SizedBox.shrink(),
            // L'ETAT DU MOIS EST LE SUJET DE L'ECRAN. Ne pas savoir s'il est
            // clos n'empeche pas de lire les chiffres, mais il faut le dire :
            // sans cela, l'absence de bouton passerait pour une decision.
            error: (error, _) => Padding(
              padding: const EdgeInsets.only(bottom: WoussonSpacing.md),
              child: WoussonNotification.error(
                message:
                    'L’état de clôture de ce mois n’a pas pu être lu. '
                    'Rafraîchissez pour réessayer.',
              ),
            ),
            data: (calendar) => _ClosureBanner(
              farmId: farmId,
              month: month,
              calendar: calendar,
              insights: insights,
            ),
          ),

          finance.when(
            loading: () => const Padding(
              padding: EdgeInsets.symmetric(vertical: WoussonSpacing.xl),
              child: WoussonLoader.inline(),
            ),
            error: (error, _) => WoussonErrorState(
              title: 'Bilan indisponible',
              description:
                  'Les chiffres du mois n’ont pas pu être lus. Vérifiez '
                  'votre connexion, puis réessayez.',
              details: '$error',
              onRetry: () => ref.invalidate(financeMetricsProvider(insights)),
            ),
            data: (rows) {
              if (rows.isEmpty) return _EmptyMonth(month: month);

              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  for (final row in rows) ...<Widget>[
                    _CurrencySummary(
                      row: row,
                      insights: insights,
                      several: rows.length > 1,
                    ),
                    const SizedBox(height: WoussonSpacing.lg),
                  ],
                  _ExpenseBreakdown(query: query),
                  _ExpenseByCategory(query: query),
                  const SizedBox(height: WoussonSpacing.lg),
                  _PendingDrafts(query: query),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

/// « ‹ septembre 2026 › ».
///
/// LE FUTUR EST FERME. On ne feuillette pas vers un mois qui n'a pas
/// commence : il n'a rien a montrer, et le bouton de cloture y serait
/// forcement inerte.
class _MonthNavigator extends ConsumerWidget {
  const _MonthNavigator();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final month = ref.watch(selectedReportMonthProvider);
    final now = DateTime.now();
    final atCurrentMonth = month.year == now.year && month.month == now.month;

    return Row(
      children: <Widget>[
        IconButton(
          tooltip: 'Mois précédent',
          icon: const Icon(Icons.chevron_left),
          onPressed: () =>
              ref.read(selectedReportMonthProvider.notifier).shift(-1),
        ),
        Expanded(
          child: Text(
            formatMonth(month),
            textAlign: TextAlign.center,
            style: theme.textTheme.titleMedium?.copyWith(
              color: WoussonColors.bluePrimary,
            ),
          ),
        ),
        IconButton(
          tooltip: 'Mois suivant',
          icon: const Icon(Icons.chevron_right),
          onPressed: atCurrentMonth
              ? null
              : () => ref.read(selectedReportMonthProvider.notifier).shift(1),
        ),
      ],
    );
  }
}

/// L'etat du mois, et le geste s'il est disponible.
class _ClosureBanner extends ConsumerWidget {
  const _ClosureBanner({
    required this.farmId,
    required this.month,
    required this.calendar,
    required this.insights,
  });

  final String farmId;
  final DateTime month;
  final ClosureCalendar calendar;
  final InsightsQuery insights;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final closure = calendar.closureFor(month);

    if (closure != null) {
      return Padding(
        padding: const EdgeInsets.only(bottom: WoussonSpacing.md),
        child: WoussonCard(
          child: Row(
            children: <Widget>[
              const Icon(Icons.lock_outline, color: WoussonColors.blueLight),
              const SizedBox(width: WoussonSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text('Mois clôturé', style: theme.textTheme.bodyLarge),
                    const SizedBox(height: WoussonSpacing.xs),
                    Text(
                      'Arrête le ${formatLongDate(closure.closedAt)}. Ces chiffres '
                      'ne bougeront plus.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: WoussonColors.blueLight,
                      ),
                    ),
                    if (closure.note != null) ...<Widget>[
                      const SizedBox(height: WoussonSpacing.xs),
                      Text(
                        closure.note!,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: WoussonColors.neutralInk,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const WoussonBadge(
                label: 'Clos',
                tone: WoussonBadgeTone.positive,
              ),
            ],
          ),
        ),
      );
    }

    if (!ref.watch(accessProvider).can(Permissions.financeClose)) {
      return const SizedBox.shrink();
    }

    // LE MOIS EN COURS NE SE CLOTURE PAS, et le dire vaut mieux que ne rien
    // afficher : le responsable qui ouvre son bilan le 20 doit savoir
    // quand il pourra l'arreter, pas chercher un bouton absent.
    if (!ClosureCalendar.isElapsed(month)) {
      return Padding(
        padding: const EdgeInsets.only(bottom: WoussonSpacing.md),
        child: WoussonNotification(
          message:
              'Ce mois n’est pas terminé. Il pourra être clôturé à partir '
              'du 1er ${formatMonth(DateTime(month.year, month.month + 1))}.',
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: WoussonSpacing.md),
      child: _CloseButton(farmId: farmId, month: month, insights: insights),
    );
  }
}

class _CloseButton extends ConsumerStatefulWidget {
  const _CloseButton({
    required this.farmId,
    required this.month,
    required this.insights,
  });

  final String farmId;
  final DateTime month;
  final InsightsQuery insights;

  @override
  ConsumerState<_CloseButton> createState() => _CloseButtonState();
}

class _CloseButtonState extends ConsumerState<_CloseButton> {
  bool _submitting = false;
  String? _error;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        WoussonButton.action(
          label: 'Clôturer ${formatMonth(widget.month)}',
          icon: Icons.lock_outline,
          expanded: true,
          onPressed: _submitting ? null : _confirm,
        ),
        if (_error != null) ...<Widget>[
          const SizedBox(height: WoussonSpacing.sm),
          WoussonNotification.error(
            message: _error!,
            onDismiss: () => setState(() => _error = null),
          ),
        ],
      ],
    );
  }

  Future<void> _confirm() async {
    final accepted = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Clôturer ${formatMonth(widget.month)} ?'),
        content: const Text(
          'Plus aucune saisie ni correction n’entrera dans ce mois : ni '
          'collecte, ni mortalité, ni mouvement de stock, ni dépense, ni '
          'vente, ni encaissement.\n\n'
          'Cette action est définitive. Une erreur découverte ensuite se '
          'répare par une écriture datée du mois en cours.',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Clôturer définitivement'),
          ),
        ],
      ),
    );

    if (accepted != true) return;

    setState(() {
      _submitting = true;
      _error = null;
    });

    try {
      final outcome = await ref
          .read(financeRepositoryProvider)
          .closePeriod(farmId: widget.farmId, month: widget.month);

      ref.invalidate(periodClosuresProvider(widget.farmId));

      if (!mounted) return;
      setState(() => _submitting = false);

      // « DEJA CLOTURE » N'EST PAS « CLOTURE ». Un second appareil ne doit
      // pas croire qu'il vient de prononcer quelque chose.
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            outcome.alreadyClosed
                ? '${formatMonth(widget.month)} était déjà clôturé.'
                : '${formatMonth(widget.month)} est clôturé.',
          ),
        ),
      );
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _error = describeFailure(
          error,
          action: 'Le mois n’a pas pu être clôturé.',
        ).message;
      });
    }
  }
}

/// Les chiffres du mois, pour une devise.
class _CurrencySummary extends ConsumerWidget {
  const _CurrencySummary({
    required this.row,
    required this.insights,
    required this.several,
  });

  final FinanceMetrics row;
  final InsightsQuery insights;
  final bool several;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);

    final cost = ref
        .watch(productionCostProvider(insights))
        .value
        ?.where((c) => c.currency == row.currency)
        .firstOrNull;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        if (several) ...<Widget>[
          Text(
            row.currency.toUpperCase(),
            style: theme.textTheme.labelSmall?.copyWith(
              color: WoussonColors.blueLight,
              letterSpacing: 0.8,
            ),
          ),
          const SizedBox(height: WoussonSpacing.sm),
        ],
        WoussonCard(
          child: MetricGrid(
            tiles: <Widget>[
              MetricTile(
                label: 'Ventes',
                value: formatAmount(row.sales, row.currency),
              ),
              MetricTile(
                label: 'Dépenses',
                value: formatAmount(row.expenses, row.currency),
              ),
              MetricTile(
                label: 'Marge',
                value: formatAmount(row.margin, row.currency),
                tone: row.margin < 0 ? WoussonColors.redAccent : null,
              ),
              MetricTile(
                label: 'Encaisse',
                value: formatAmount(row.collected, row.currency),
              ),
              MetricTile(
                label: 'Coût par alvéole',
                // Null, et non zero : un cout par alveole de zero
                // laisserait croire a une production gratuite.
                value: switch (cost?.costPerTray) {
                  null => null,
                  final double perTray => formatAmount(perTray, row.currency),
                },
              ),
              MetricTile(
                label: 'Alvéoles produites',
                value: cost?.traysProduced.toStringAsFixed(0),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Ce que la ferme a paye, poste par poste.
///
/// COMPTE LES CONFIRMEES SEULEMENT, comme `finance_by_period` : la somme
/// des lignes affichees doit egaler le total affiche juste au-dessus, sans
/// quoi le responsable cherche l'ecart au lieu de lire son bilan.
class _ExpenseBreakdown extends ConsumerWidget {
  const _ExpenseBreakdown({required this.query});

  final MonthQuery query;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final expenses = ref.watch(monthExpensesProvider(query));

    return expenses.when(
      loading: () => const WoussonLoader.inline(),
      error: (error, _) => WoussonNotification.error(
        message:
            'Le détail des dépenses n’a pas pu être lu. Les totaux '
            'ci-dessus restent justes.',
      ),
      data: (list) {
        final counted = list
            .where((e) => e.status.countsInTotals)
            .toList(growable: false);
        if (counted.isEmpty) return const SizedBox.shrink();

        final byCategory = <ExpenseCategory, double>{};
        for (final expense in counted) {
          byCategory.update(
            expense.category,
            (total) => total + expense.amount,
            ifAbsent: () => expense.amount,
          );
        }

        final ordered = byCategory.entries.toList()
          ..sort((a, b) => b.value.compareTo(a.value));
        final currency = counted.first.currency;

        return WoussonCard(
          title: 'Dépenses par poste',
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              for (final entry in ordered)
                _AmountLine(
                  label: entry.key.label,
                  amount: formatAmount(entry.value, currency),
                ),
            ],
          ),
        );
      },
    );
  }
}

/// Le meme total, decompose par ce qu'il a nourri : pondeuses, poussins,
/// ou toute la ferme.
///
/// LES TROIS LIGNES S'ADDITIONNENT AU TOTAL, pour la meme raison que les
/// postes : confirmees seulement. Rien n'est reparti -- une depense commune
/// reste commune, et l'eleveur voit ce qu'elle pese au lieu d'une quote-part
/// que personne n'a decidee (ADR-021).
///
/// ABSENTE TANT QUE TOUT EST COMMUN. Une ferme qui ne rattache aucune
/// depense lirait trois lignes dont une egale au total et deux a zero :
/// une carte qui repete le chiffre du dessus sans rien apprendre.
class _ExpenseByCategory extends ConsumerWidget {
  const _ExpenseByCategory({required this.query});

  final MonthQuery query;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final list = ref.watch(monthExpensesProvider(query)).value;
    if (list == null) return const SizedBox.shrink();

    final counted = list
        .where((e) => e.status.countsInTotals)
        .toList(growable: false);
    if (counted.every((e) => e.livestockCategory == null)) {
      return const SizedBox.shrink();
    }

    double sumOf(LivestockCategory? category) => counted
        .where((e) => e.livestockCategory == category)
        .fold(0, (total, e) => total + e.amount);

    final currency = counted.first.currency;

    return Padding(
      padding: const EdgeInsets.only(top: WoussonSpacing.lg),
      child: WoussonCard(
        title: 'Dépenses par rattachement',
        subtitle: 'Les poussins restent hors du coût par alvéole',
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            _AmountLine(
              label: LivestockCategory.layer.label,
              amount: formatAmount(sumOf(LivestockCategory.layer), currency),
            ),
            _AmountLine(
              label: LivestockCategory.chick.label,
              amount: formatAmount(sumOf(LivestockCategory.chick), currency),
            ),
            _AmountLine(
              label: 'Communes',
              amount: formatAmount(sumOf(null), currency),
            ),
          ],
        ),
      ),
    );
  }
}

class _AmountLine extends StatelessWidget {
  const _AmountLine({required this.label, required this.amount});

  final String label;
  final String amount;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.only(bottom: WoussonSpacing.xs),
      child: Row(
        children: <Widget>[
          Expanded(child: Text(label, style: theme.textTheme.bodyMedium)),
          Text(
            amount,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: WoussonColors.bluePrimary,
            ),
          ),
        ],
      ),
    );
  }
}

/// Les brouillons du mois, s'il en reste.
///
/// CLOTURER LES FIGE HORS DES TOTAUX POUR TOUJOURS. C'est la seule chose
/// que le responsable doit verifier avant de prononcer, et rien ailleurs
/// ne la lui dit : un brouillon n'apparait dans aucun agregat, donc dans
/// aucun chiffre de cet ecran.
class _PendingDrafts extends ConsumerWidget {
  const _PendingDrafts({required this.query});

  final MonthQuery query;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final expenses = ref.watch(monthExpensesProvider(query)).value;
    final sales = ref.watch(monthSalesProvider(query)).value;
    if (expenses == null || sales == null) return const SizedBox.shrink();

    final drafts =
        expenses.where((e) => e.status == FinancialStatus.draft).length +
        sales.where((s) => s.status == FinancialStatus.draft).length;

    if (drafts == 0) return const SizedBox.shrink();

    return WoussonNotification(
      message: drafts == 1
          ? 'Une écriture de ce mois est encore en brouillon : elle ne '
                'compte dans aucun chiffre ci-dessus, et la clôture l’y '
                'laissera pour toujours.'
          : '$drafts écritures de ce mois sont encore en brouillon : elles '
                'ne comptent dans aucun chiffre ci-dessus, et la clôture '
                'les y laissera pour toujours.',
    );
  }
}

class _EmptyMonth extends StatelessWidget {
  const _EmptyMonth({required this.month});

  final DateTime month;

  @override
  Widget build(BuildContext context) {
    return WoussonCard(
      title: 'Aucun mouvement',
      subtitle: 'Ni vente ni dépense en ${formatMonth(month)}',
      child: Text(
        'Un mois sans écriture peut tout de même être clôturé : c’est ce '
        'qui permet d’arreter les mois suivants.',
        style: Theme.of(
          context,
        ).textTheme.bodySmall?.copyWith(color: WoussonColors.blueLight),
      ),
    );
  }
}
