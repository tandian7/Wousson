import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../insights/domain/period.dart';
import '../../insights/presentation/insights_providers.dart' show InsightsQuery;
import '../data/finance_repository.dart';
import '../domain/finance.dart';
import '../domain/period_closure.dart';

/// Depenses d'une ferme, par filtre. Une saisie invalide la famille entiere.
final expensesProvider = FutureProvider.family<List<Expense>, ExpenseListQuery>(
  (ref, query) {
    return ref
        .watch(financeRepositoryProvider)
        .expenses(
          query.farmId,
          from: query.window.from,
          to: query.window.to,
          scope: query.scope,
          withoutProofOnly: query.withoutProofOnly,
        );
  },
);

/// Total confirme de la periode et du filtre, par devise.
final expenseTotalsProvider =
    FutureProvider.family<List<CurrencyTotal>, ExpenseListQuery>((ref, query) {
      return ref
          .watch(financeRepositoryProvider)
          .expenseTotals(
            query.farmId,
            from: query.window.from,
            to: query.window.to,
            scope: query.scope,
          );
    });

@immutable
class ExpenseListQuery {
  const ExpenseListQuery(
    this.farmId,
    this.window, [
    this.scope = ExpenseScope.all,
    this.withoutProofOnly = false,
  ]);

  final String farmId;
  final PeriodWindow window;
  final ExpenseScope scope;

  /// Filtre de la liste seulement : le total reste celui de la période.
  final bool withoutProofOnly;

  @override
  bool operator ==(Object other) =>
      other is ExpenseListQuery &&
      other.farmId == farmId &&
      other.window == window &&
      other.scope == scope &&
      other.withoutProofOnly == withoutProofOnly;

  @override
  int get hashCode => Object.hash(farmId, window, scope, withoutProofOnly);
}

/// Ventes de la periode choisie.
///
/// A COTE DE [salesProvider], qui reste sans periode : les creances en ont
/// besoin, et une facture impayee de mars l'est encore en juin.
final periodSalesProvider = FutureProvider.family<List<Sale>, InsightsQuery>((
  ref,
  query,
) {
  return ref
      .watch(financeRepositoryProvider)
      .sales(query.farmId, from: query.window.from, to: query.window.to);
});

/// Ventes d'une ferme.
final salesProvider = FutureProvider.family<List<Sale>, String>((ref, farmId) {
  return ref.watch(financeRepositoryProvider).sales(farmId);
});

/// Oeufs vendables d'une ferme a une date (ADR-046), sans entamer ce qui
/// est deja vendu apres. La base refuse une vente qui le depasse ; la
/// feuille de vente le dit avant l'envoi.
final eggStockProvider = FutureProvider.autoDispose
    .family<int, ({String farmId, DateTime day})>((ref, key) {
      return ref.watch(financeRepositoryProvider).eggStock(key.farmId, key.day);
    });

/// Creances : ventes confirmees qui restent dues.
///
/// C'est ce que le gestionnaire vient chercher, la liste de ce qu'il doit
/// relancer, et non l'ensemble des ventes.
final receivablesProvider = FutureProvider.family<List<SaleBalance>, String>((
  ref,
  farmId,
) {
  return ref
      .watch(financeRepositoryProvider)
      .balances(farmId, onlyOutstanding: true);
});

/// Soldes de toutes les ventes confirmees, indexes par vente.
///
/// Sert a l'ecran Ventes : afficher « payee » ou « reste 840 000 GNF » sur
/// chaque ligne, sans une requete par vente.
final saleBalancesProvider =
    FutureProvider.family<Map<String, SaleBalance>, String>((
      ref,
      farmId,
    ) async {
      final list = await ref.watch(financeRepositoryProvider).balances(farmId);
      return <String, SaleBalance>{for (final b in list) b.saleId: b};
    });

/// Reglements d'une vente.
final paymentsProvider = FutureProvider.family<List<Payment>, String>((
  ref,
  saleId,
) {
  return ref.watch(financeRepositoryProvider).paymentsFor(saleId);
});

/// Mois arretes pour cette ferme (ADR-016).
///
/// LU PAR TOUS LES ROLES. La cloture ferme aussi la collecte : l'ecran de
/// saisie doit pouvoir le dire au lieu de laisser partir une saisie qui
/// reviendra refusee.
final periodClosuresProvider = FutureProvider.family<ClosureCalendar, String>((
  ref,
  farmId,
) {
  return ref.watch(financeRepositoryProvider).closures(farmId);
});

/// Le calendrier des cloture, ou un calendrier vide tant qu'il se charge.
///
/// UNE LECTURE QUI N'A PAS ABOUTI N'INTERDIT RIEN. Bloquer une saisie
/// parce qu'on ignore l'etat du mois ferait passer une panne de reseau pour
/// une cloture. Le verrou est serveur : au pire, le refus arrive une
/// seconde plus tard, avec sa raison.
final closureCalendarProvider = Provider.family<ClosureCalendar, String>((
  ref,
  farmId,
) {
  return ref.watch(periodClosuresProvider(farmId)).value ??
      ClosureCalendar.open;
});

/// Une ferme et un mois : l'argument du bilan mensuel.
///
/// Le mois est NORMALISE des la construction : deux ecrans qui demandent
/// « septembre » par deux dates differentes doivent partager le meme cache,
/// sans quoi la ferme relit la meme chose a chaque jour du mois.
@immutable
class MonthQuery {
  MonthQuery(this.farmId, DateTime day) : month = ClosureCalendar.monthOf(day);

  final String farmId;
  final DateTime month;

  @override
  bool operator ==(Object other) =>
      other is MonthQuery && other.farmId == farmId && other.month == month;

  @override
  int get hashCode => Object.hash(farmId, month);
}

/// Mois affiche par le bilan.
///
/// LE MOIS ECOULE PAR DEFAUT, pas le mois en cours. Le bilan sert a
/// arreter un mois, et un mois qu'on n'a pas fini de vivre ne s'arrete pas.
/// L'ouvrir sur septembre le 3 octobre, c'est ouvrir sur la question qu'on
/// vient poser.
class SelectedReportMonth extends Notifier<DateTime> {
  @override
  DateTime build() {
    final now = DateTime.now();
    return DateTime(now.year, now.month - 1);
  }

  void select(DateTime month) => state = ClosureCalendar.monthOf(month);

  void shift(int months) => state = DateTime(state.year, state.month + months);
}

final selectedReportMonthProvider =
    NotifierProvider<SelectedReportMonth, DateTime>(SelectedReportMonth.new);

/// Depenses du mois affiche, tous statuts.
///
/// TOUS STATUTS, et c'est le point : le bilan doit montrer les brouillons
/// qui ne comptent pas encore. Clore un mois les fige hors des totaux pour
/// toujours, et le responsable doit le voir avant de prononcer.
final monthExpensesProvider = FutureProvider.family<List<Expense>, MonthQuery>((
  ref,
  query,
) {
  return ref
      .watch(financeRepositoryProvider)
      .expenses(query.farmId, month: query.month);
});

final monthSalesProvider = FutureProvider.family<List<Sale>, MonthQuery>((
  ref,
  query,
) {
  return ref
      .watch(financeRepositoryProvider)
      .sales(query.farmId, month: query.month);
});

/// Justificatifs d'une depense, avec leurs URL signees.
///
/// `autoDispose` implicite des providers Riverpod 3 : les URL expirent au
/// bout d'une heure, et les garder en memoire apres fermeture de l'ecran
/// ne servirait qu'a en afficher de perimees.
final expenseAttachmentsProvider =
    FutureProvider.family<
      List<AttachmentLink>,
      ({String organizationId, String expenseId})
    >((ref, key) {
      return ref
          .watch(financeRepositoryProvider)
          .expenseAttachments(key.organizationId, key.expenseId);
    });
