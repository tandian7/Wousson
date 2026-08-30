import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../data/finance_repository.dart';
import '../domain/finance.dart';

/// Depenses d'une ferme.
final expensesProvider = FutureProvider.family<List<Expense>, String>((
  ref,
  farmId,
) {
  return ref.watch(financeRepositoryProvider).expenses(farmId);
});

/// Ventes d'une ferme.
final salesProvider = FutureProvider.family<List<Sale>, String>((ref, farmId) {
  return ref.watch(financeRepositoryProvider).sales(farmId);
});

/// Creances : ventes confirmees qui restent dues.
///
/// C'est ce que le gestionnaire vient chercher -- la liste de ce qu'il doit
/// relancer -- et non l'ensemble des ventes.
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

/// Justificatifs d'une depense, avec leurs URL signees.
///
/// `autoDispose` implicite des providers Riverpod 3 : les URL expirent au
/// bout d'une heure, et les garder en memoire apres fermeture de l'ecran
/// ne servirait qu'a en afficher de perimees.
final expenseAttachmentsProvider =
    FutureProvider.family<List<AttachmentLink>, String>((ref, expenseId) {
      return ref.watch(financeRepositoryProvider).expenseAttachments(expenseId);
    });
