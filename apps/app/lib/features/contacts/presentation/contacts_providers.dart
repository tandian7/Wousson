import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../finance/domain/finance.dart';
import '../domain/contact.dart';
import '../domain/receivable_reminder.dart';

/// Tout le carnet de l'organisation. Une écriture l'invalide.
final contactsProvider = FutureProvider<List<Contact>>((ref) {
  return ref.watch(contactsRepositoryProvider).contacts();
});

final contactProvider = FutureProvider.family<Contact, String>((ref, id) {
  return ref.watch(contactsRepositoryProvider).contact(id);
});

/// Indicatif du pays de l'organisation, ou `null`.
final organizationDialCodeProvider = FutureProvider<String?>((ref) async {
  final org = (await ref.watch(userContextProvider.future)).organizationId;
  if (org == null) return null;
  return ref.watch(contactsRepositoryProvider).organizationDialCode(org);
});

final contactSummaryProvider =
    FutureProvider.family<List<ContactFarmSummary>, String>((ref, id) {
      return ref.watch(contactsRepositoryProvider).summary(id);
    });

final supplierFeedPricesProvider =
    FutureProvider.family<List<SupplierFeedPrice>, String>((ref, id) {
      return ref.watch(contactsRepositoryProvider).supplierFeedPrices(id);
    });

final contactSalesProvider = FutureProvider.family<List<Sale>, String>((
  ref,
  id,
) {
  return ref.watch(contactsRepositoryProvider).sales(id);
});

final contactExpensesProvider = FutureProvider.family<List<Expense>, String>((
  ref,
  id,
) {
  return ref.watch(contactsRepositoryProvider).expenses(id);
});

final unlinkedCustomerNamesProvider =
    FutureProvider<List<UnlinkedCustomerName>>((ref) {
      return ref.watch(contactsRepositoryProvider).unlinkedCustomerNames();
    });

/// Dernière relance de chaque client (ADR-050), une seule lecture pour
/// la fiche comme pour Créances.
final lastRemindersProvider = FutureProvider<Map<String, ReceivableReminder>>(
  (ref) => ref.watch(contactsRepositoryProvider).lastReminders(),
);

/// Relit tout ce qui dépend du carnet après une écriture.
void invalidateContacts(WidgetRef ref, {String? contactId}) {
  ref
    ..invalidate(contactsProvider)
    ..invalidate(unlinkedCustomerNamesProvider)
    ..invalidate(lastRemindersProvider);
  if (contactId != null) {
    ref
      ..invalidate(contactProvider(contactId))
      ..invalidate(contactSummaryProvider(contactId))
      ..invalidate(supplierFeedPricesProvider(contactId))
      ..invalidate(contactSalesProvider(contactId))
      ..invalidate(contactExpensesProvider(contactId));
  }
}
