import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/providers.dart';
import '../../../app/shell/navigation_layout.dart' show NavLabel, tabsFor;
import '../../../app/theme/wousson_colors.dart';
import '../../../app/theme/wousson_theme.dart';
import '../../../core/errors/user_message.dart';
import '../../../core/i18n/l10n.dart';
import '../../../core/permissions/permissions.dart';
import '../../../shared/models/measurement_unit.dart';
import '../../../shared/widgets/wousson_badge.dart';
import '../../../shared/widgets/wousson_empty_state.dart';
import '../../../shared/widgets/wousson_error_state.dart';
import '../../../shared/widgets/wousson_icon.dart';
import '../../../shared/widgets/wousson_list_row.dart';
import '../../../shared/widgets/wousson_loader.dart';
import '../../documents/domain/business_document.dart';
import '../../documents/domain/document_assembly.dart';
import '../../documents/presentation/document_action.dart';
import '../../farms/presentation/current_farm_guard.dart';
import '../../insights/presentation/insights_providers.dart';
import '../../insights/presentation/metric_widgets.dart' show formatAmount;
import '../../insights/presentation/period_selector.dart';
import '../../livestock/presentation/livestock_providers.dart';
import '../../notifications/presentation/notifications_providers.dart';
import '../domain/finance.dart';
import '../domain/period_closure.dart';
import 'finance_providers.dart';
import 'payment_sheet.dart';
import 'period_total.dart';
import 'sale_sheet.dart';

/// Ventes de la ferme.
///
/// CHAQUE LIGNE DIT SON RESTE DU. « Payee » et « reste 840 000 » repondent a
/// la question que le gestionnaire se pose en regardant la liste ; l'obliger
/// a ouvrir chaque vente pour la connaitre rendrait l'ecran inutile.
class SalesScreen extends ConsumerWidget {
  const SalesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return CurrentFarmGuard(
      builder: (context, farmId) => _SalesBody(farmId: farmId),
    );
  }
}

/// Les autres ecrans de l'argent, depuis l'onglet qui porte ce nom.
///
/// L'ESSAI DU 18 NOVEMBRE N'A PAS TROUVE LES DEPENSES : l'onglet « Argent »
/// du responsable ouvre les ventes, et rien n'y menait ailleurs. Seuls
/// apparaissent les ecrans permis et absents de la barre.
class _MoneyShortcuts extends ConsumerWidget {
  const _MoneyShortcuts();

  static const List<(String, NavLabel, String, IconData)> _entries =
      <(String, NavLabel, String, IconData)>[
        (
          '/expenses',
          NavLabel.expenses,
          Permissions.financeRead,
          Icons.payments_outlined,
        ),
        (
          '/receivables',
          NavLabel.receivables,
          Permissions.financeRead,
          Icons.request_quote_outlined,
        ),
        (
          '/margins',
          NavLabel.margins,
          Permissions.reportsRead,
          Icons.trending_up_outlined,
        ),
      ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final access = ref.watch(accessProvider);
    final onTabBar = tabsFor(access).map((tab) => tab.path).toSet();
    final shown = <(String, NavLabel, String, IconData)>[
      for (final entry in _entries)
        if (access.can(entry.$3) && !onTabBar.contains(entry.$1)) entry,
    ];
    if (shown.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(bottom: WoussonSpacing.md),
      child: Wrap(
        spacing: WoussonSpacing.sm,
        runSpacing: WoussonSpacing.sm,
        children: <Widget>[
          for (final (path, label, _, icon) in shown)
            ActionChip(
              avatar: Icon(icon, size: 18),
              label: Text(label.of(context.l10n)),
              onPressed: () => context.go(path),
            ),
        ],
      ),
    );
  }
}

class _SalesBody extends ConsumerWidget {
  const _SalesBody({required this.farmId});

  final String farmId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final query = InsightsQuery(farmId, ref.watch(focusedWindowProvider));
    final sales = ref.watch(periodSalesProvider(query));
    final balances = ref.watch(saleBalancesProvider(farmId)).value;
    final canWrite = ref.watch(accessProvider).can(Permissions.salesCreate);
    final closures = ref.watch(closureCalendarProvider(farmId));

    // Le total vient du calcul de la carte Finance : les deux chiffres sont
    // le meme, par construction.
    final totals = ref
        .watch(financeMetricsProvider(query))
        .whenData(
          (rows) => <CurrencyTotal>[
            for (final row in rows) CurrencyTotal(row.currency, row.sales),
          ],
        );

    return Scaffold(
      body: Column(
        children: <Widget>[
          const PeriodFilterBar(),
          Expanded(
            child: RefreshIndicator(
              onRefresh: () async {
                ref
                  ..invalidate(periodSalesProvider(query))
                  ..invalidate(financeMetricsProvider(query))
                  ..invalidate(saleBalancesProvider(farmId));
                await ref.read(periodSalesProvider(query).future);
              },
              child: ListView(
                padding: WoussonInsets.listUnderFloatingButton,
                children: <Widget>[
                  PeriodTotal(totals: totals),
                  const SizedBox(height: WoussonSpacing.md),
                  const _MoneyShortcuts(),
                  ...sales.when(
                    loading: () => const <Widget>[WoussonLoader.inline()],
                    error: (error, _) => <Widget>[
                      WoussonErrorState(
                        title: context.l10n.finSaleUnavailableTitle,
                        description: context.l10n.finSaleUnavailableDescription,
                        details: '$error',
                        onRetry: () =>
                            ref.invalidate(periodSalesProvider(query)),
                      ),
                    ],
                    data: (list) => list.isEmpty
                        ? <Widget>[
                            WoussonEmptyState(
                              glyph: WoussonGlyph.ventes,
                              title: context.l10n.finSaleNoneTitle,
                              description: context.l10n.finSaleNoneDescription,
                            ),
                          ]
                        : <Widget>[
                            for (final sale in list)
                              _SaleCard(
                                sale: sale,
                                balance: balances?[sale.id],
                                farmId: farmId,
                                canWrite: canWrite,
                                monthClosed: closures.isClosed(sale.occurredOn),
                              ),
                          ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
      floatingActionButton: canWrite
          ? FloatingActionButton.extended(
              onPressed: () => _open(context, farmId),
              icon: const Icon(Icons.add),
              label: Text(context.l10n.finSaleShort),
            )
          : null,
    );
  }

  static void _open(BuildContext context, String farmId) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => SaleSheet(farmId: farmId),
    );
  }
}

class _SaleCard extends StatelessWidget {
  const _SaleCard({
    required this.sale,
    required this.balance,
    required this.farmId,
    required this.canWrite,
    required this.monthClosed,
  });

  final Sale sale;
  final SaleBalance? balance;
  final String farmId;
  final bool canWrite;

  /// Le mois de la vente a ete arrete par le responsable (ADR-016).
  final bool monthClosed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    // Toucher une vente ouvre ses reglements : pour encaisser ce qui reste
    // du, et, une fois soldee, pour retrouver le recu d'un reglement
    // que le client conteste. La correction de la vente elle-meme passe par
    // le menu, parce qu'elle est plus rare et plus lourde de consequences.
    final owing = balance != null && !balance!.isSettled;

    return WoussonListRow(
      onTap: canWrite && balance != null
          ? () => showModalBottomSheet<void>(
              context: context,
              isScrollControlled: true,
              builder: (_) =>
                  PaymentSheet(sale: sale, balance: balance!, farmId: farmId),
            )
          : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  // « 12 alveoles », et non « 12 alveole » suivi d'un
                  // separateur et de « Oeufs ». L'unite dit deja ce qui
                  // est vendu quand elle lui est propre ; repeter le
                  // produit ajoutait un mot sans ajouter une information.
                  _describeSale(sale, context.l10n),
                  style: theme.textTheme.bodyLarge,
                ),
              ),
              Text(
                formatAmount(sale.totalAmount, sale.currency),
                style: theme.textTheme.titleMedium?.copyWith(
                  color: WoussonColors.bluePrimary,
                ),
              ),
            ],
          ),
          const SizedBox(height: WoussonSpacing.xs),
          Row(
            children: <Widget>[
              Text(
                _shortDate(sale.occurredOn),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: WoussonColors.textMuted,
                ),
              ),
              if (sale.customerName != null)
                Expanded(
                  child: Text(
                    context.l10n.finSoldTo(sale.customerName!),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: WoussonColors.textMuted,
                    ),
                  ),
                )
              else
                const Spacer(),
              _SettlementBadge(balance: balance, status: sale.status),

              // LA FACTURE N'EXISTE QU'APRES CONFIRMATION. Un brouillon
              // n'a pas de numero, donc rien a imprimer : le bouton ne
              // s'affiche pas plutot que de s'afficher inerte.
              //
              // RESERVE AU GESTIONNAIRE. C'est lui qui tient les comptes ;
              // le responsable lit les ventes en lecture seule et n'a pas
              // a emettre les pieces qu'il n'a pas enregistrees.
              if (canWrite && sale.documentNumber != null)
                DocumentAction(
                  farmId: farmId,
                  compact: true,
                  kind: DocumentKind.invoice,
                  compose: (issuer, farmName) => invoiceFor(
                    sale: sale,
                    issuer: issuer,
                    farmName: farmName,
                    balance: balance,
                  ),
                ),

              if (canWrite && sale.isEditable && !monthClosed)
                _SaleMenu(sale: sale, farmId: farmId),
            ],
          ),

          // LE MOIS CLOS SE DIT. Sans cette ligne, l'absence de menu
          // passerait pour un droit manquant.
          if (monthClosed) ...<Widget>[
            const SizedBox(height: WoussonSpacing.xs),
            Row(
              children: <Widget>[
                const Icon(
                  Icons.lock_outline,
                  size: 14,
                  color: WoussonColors.textMuted,
                ),
                const SizedBox(width: WoussonSpacing.xs),
                Text(
                  context.l10n.finMonthClosed(formatMonth(sale.occurredOn)),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: WoussonColors.textMuted,
                  ),
                ),
              ],
            ),
          ],
          if (owing) ...<Widget>[
            const SizedBox(height: WoussonSpacing.xs),
            Text(
              context.l10n.finOutstanding(
                formatAmount(balance!.outstanding, balance!.currency),
              ),
              style: theme.textTheme.bodySmall?.copyWith(
                color: WoussonColors.redAccent,
              ),
            ),
          ],
        ],
      ),
    );
  }

  static String _shortDate(DateTime date) =>
      '${date.day.toString().padLeft(2, '0')}/'
      '${date.month.toString().padLeft(2, '0')}/${date.year}';
}

/// Corriger une vente, ou la sortir des comptes.
///
/// SORTIR UNE VENTE DEJA ENCAISSEE EST REFUSE PAR LE SERVEUR
/// (`app.guard_sale_covers_payments`) : l'argent recu se retrouverait
/// rattache a une vente que plus aucun total ne compte. Le message le dit,
/// et l'ecran le laisse passer tel quel plutot que de le reformuler ici,
/// deux redactions de la meme regle finissent par diverger.
class _SaleMenu extends ConsumerStatefulWidget {
  const _SaleMenu({required this.sale, required this.farmId});

  final Sale sale;
  final String farmId;

  @override
  ConsumerState<_SaleMenu> createState() => _SaleMenuState();
}

class _SaleMenuState extends ConsumerState<_SaleMenu> {
  bool _busy = false;

  @override
  Widget build(BuildContext context) {
    if (_busy) {
      return const Padding(
        padding: EdgeInsets.all(WoussonSpacing.sm),
        child: SizedBox(
          width: 16,
          height: 16,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      );
    }

    final cancelled = widget.sale.status == FinancialStatus.cancelled;

    return PopupMenuButton<_SaleAction>(
      tooltip: context.l10n.finActions,
      icon: const Icon(
        Icons.more_vert,
        size: 20,
        color: WoussonColors.textMuted,
      ),
      onSelected: _run,
      itemBuilder: (context) => <PopupMenuEntry<_SaleAction>>[
        PopupMenuItem<_SaleAction>(
          value: _SaleAction.edit,
          child: Text(context.l10n.finCorrect),
        ),
        if (cancelled)
          PopupMenuItem<_SaleAction>(
            value: _SaleAction.restore,
            child: Text(context.l10n.finRestore),
          )
        else
          PopupMenuItem<_SaleAction>(
            value: _SaleAction.cancel,
            child: Text(context.l10n.finCancelSale),
          ),
      ],
    );
  }

  Future<void> _run(_SaleAction action) async {
    if (action == _SaleAction.edit) {
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        builder: (_) => SaleSheet(farmId: widget.farmId, existing: widget.sale),
      );
      return;
    }

    if (action == _SaleAction.cancel) {
      final accepted = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(context.l10n.finCancelSaleQuestion),
          content: Text(context.l10n.finCancelSaleExplanation),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: Text(context.l10n.finGoBack),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: Text(context.l10n.finCancelSale),
            ),
          ],
        ),
      );
      if (accepted != true) return;
    }

    if (!mounted) return;
    setState(() => _busy = true);

    final repository = ref.read(financeRepositoryProvider);
    // PRIS AVANT L'APPEL. La recette du 12 decembre a vu une annulation
    // refusee sans un mot : la ligne peut etre reconstruite pendant la
    // requete, et un refus ne doit pas se perdre avec elle.
    final messenger = ScaffoldMessenger.of(context);
    final failedAction = context.l10n.finSaleUpdateFailedAction;

    try {
      await switch (action) {
        _SaleAction.cancel => repository.cancelSale(widget.sale),
        _SaleAction.restore => repository.restoreSale(widget.sale),
        _SaleAction.edit => Future<void>.value(),
      };
      ref
        ..invalidate(salesProvider(widget.farmId))
        ..invalidate(periodSalesProvider)
        ..invalidate(financeMetricsProvider)
        ..invalidate(saleBalancesProvider(widget.farmId))
        ..invalidate(receivablesProvider(widget.farmId))
        // Annuler une reforme rend les betes, la retablir les ressort.
        ..invalidate(farmPopulationProvider(widget.farmId))
        ..invalidate(livestockEventsProvider(widget.farmId))
        ..invalidate(notificationsProvider);
    } on Object catch (error) {
      if (mounted) setState(() => _busy = false);
      messenger.showSnackBar(
        SnackBar(
          content: Text(describeFailure(error, action: failedAction).message),
        ),
      );
    }
  }
}

enum _SaleAction { edit, cancel, restore }

/// Payee, partielle, ou a credit.
///
/// TROIS ETATS, PAS DEUX. « Partielle » est le cas le plus frequent sur un
/// marche : le confondre avec « a credit » ferait relancer un client qui a
/// deja paye la moitie, et avec « payee » ferait oublier le reste.
class _SettlementBadge extends StatelessWidget {
  const _SettlementBadge({required this.balance, required this.status});

  final SaleBalance? balance;
  final FinancialStatus status;

  @override
  Widget build(BuildContext context) {
    final b = balance;

    // UNE VENTE ANNULEE N'EST PAS UN BROUILLON. Elle sort aussi de la vue
    // des creances, et l'essai du 21 novembre la lisait « Brouillon ».
    if (status == FinancialStatus.cancelled ||
        status == FinancialStatus.reversed) {
      return WoussonBadge(
        label: context.l10n.finBadgeCancelled,
        tone: WoussonBadgeTone.neutral,
      );
    }

    // Pas de solde : la vente est en brouillon, donc absente de la vue des
    // creances. On ne dit ni « payee » ni « due », on dit ce qu'elle est.
    if (b == null) {
      return WoussonBadge(
        label: context.l10n.finBadgeDraft,
        tone: WoussonBadgeTone.neutral,
      );
    }

    if (b.isSettled) {
      return WoussonBadge(
        label: context.l10n.finBadgePaid,
        tone: WoussonBadgeTone.positive,
      );
    }
    if (b.isPartial) {
      return WoussonBadge(
        label: context.l10n.finBadgePartial,
        tone: WoussonBadgeTone.pending,
      );
    }
    return WoussonBadge(
      label: context.l10n.finBadgeCredit,
      tone: WoussonBadgeTone.critical,
    );
  }
}

/// « 12 alveoles », « 8 poules », « 40 kg de fiente ».
///
/// LE PRODUIT N'EST NOMME QUE S'IL AJOUTE QUELQUE CHOSE. « Alveoles » et
/// « poules » designent deja ce qui est vendu ; « 40 kg », non, il faut
/// alors dire de quoi. La regle est la meme partout : on n'ecrit pas deux
/// fois la meme information de part et d'autre d'un separateur.
String _describeSale(Sale sale, AppLocalizations l) {
  final quantity = MeasurementUnit.describe(sale.quantity, sale.unit, l);
  final unit = MeasurementUnit.fromWire(sale.unit);

  final speaksForItself =
      unit == MeasurementUnit.tray || unit == MeasurementUnit.hen;

  if (speaksForItself) return quantity;

  // « 40 kg d’œufs », pas « 40 kg de œufs ». L'elision se fait ici parce
  // que le libelle du produit vient d'un enum, pas d'une phrase ; en
  // anglais, les deux cles disent « of ».
  final produit = sale.type.labelIn(l).toLowerCase();
  final elide = 'aeiouyœéèêàâh'.contains(produit[0]);

  return elide
      ? l.finQuantityOfVowel(quantity, produit)
      : l.finQuantityOf(quantity, produit);
}
