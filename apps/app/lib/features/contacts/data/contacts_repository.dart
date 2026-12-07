import 'package:supabase_flutter/supabase_flutter.dart' as supabase;
import 'package:uuid/uuid.dart';

import '../../finance/domain/finance.dart';
import '../domain/contact.dart';
import '../domain/receivable_reminder.dart';

/// Accès au carnet (ADR-049). RLS borne tout à l'organisation.
class ContactsRepository {
  const ContactsRepository(this._client, {Uuid uuid = const Uuid()})
    : _uuid = uuid;

  final supabase.SupabaseClient _client;
  final Uuid _uuid;

  /// Tout le carnet : la recherche se fait dans l'application.
  Future<List<Contact>> contacts() async {
    final rows = await _client.from('contacts').select().order('name');
    return rows.map(Contact.fromRow).toList(growable: false);
  }

  Future<Contact> contact(String id) async {
    final row = await _client.from('contacts').select().eq('id', id).single();
    return Contact.fromRow(row);
  }

  /// Indicatif du pays de l'organisation, pour compléter un numéro local.
  Future<String?> organizationDialCode(String organizationId) async {
    final row = await _client
        .from('organizations')
        .select('country_code')
        .eq('id', organizationId)
        .maybeSingle();
    return dialCodeFor(row?['country_code'] as String?);
  }

  Future<Contact> create({
    required String organizationId,
    required String name,
    String? phone,
    String? locality,
    String? notes,
    bool isCustomer = true,
    bool isSupplier = false,
  }) async {
    final row = await _client
        .from('contacts')
        .insert(<String, Object?>{
          'organization_id': organizationId,
          'name': name.trim(),
          'phone': ?phone,
          'locality': ?_blankToNull(locality),
          'notes': ?_blankToNull(notes),
          'is_customer': isCustomer,
          'is_supplier': isSupplier,
          'operation_id': _uuid.v4(),
        })
        .select()
        .single();
    return Contact.fromRow(row);
  }

  Future<Contact> update(
    Contact contact, {
    required String name,
    required String? phone,
    required String? locality,
    required String? notes,
    required bool isCustomer,
    required bool isSupplier,
  }) async {
    final row = await _client
        .from('contacts')
        .update(<String, Object?>{
          'name': name.trim(),
          'phone': phone,
          'locality': _blankToNull(locality),
          'notes': _blankToNull(notes),
          'is_customer': isCustomer,
          'is_supplier': isSupplier,
        })
        .eq('id', contact.id)
        .select()
        .single();
    return Contact.fromRow(row);
  }

  Future<void> setArchived(String id, {required bool archived}) async {
    await _client
        .from('contacts')
        .update(<String, Object?>{
          'archived_at': archived
              ? DateTime.now().toUtc().toIso8601String()
              : null,
        })
        .eq('id', id);
  }

  /// Efface une fiche jamais rattachée. Une fiche rattachée est retenue par
  /// la base : l'écran propose alors l'archivage.
  Future<void> delete(String id) async {
    await _client.from('contacts').delete().eq('id', id);
  }

  Future<void> merge({required String keepId, required String absorbId}) =>
      _client.rpc<void>(
        'merge_contacts',
        params: <String, Object?>{'p_keep_id': keepId, 'p_absorb_id': absorbId},
      );

  /// Rattache les ventes sans fiche qui portent ce nom. Rend leur nombre.
  Future<int> attachSalesByName(String contactId, String name) async {
    final count = await _client.rpc<dynamic>(
      'attach_sales_by_name',
      params: <String, Object?>{'p_contact_id': contactId, 'p_name': name},
    );
    return (count as num?)?.toInt() ?? 0;
  }

  Future<List<UnlinkedCustomerName>> unlinkedCustomerNames() async {
    final rows = await _client.rpc<List<dynamic>>('unlinked_customer_names');
    return rows
        .cast<Map<String, dynamic>>()
        .map(UnlinkedCustomerName.fromRow)
        .toList(growable: false);
  }

  Future<List<ContactFarmSummary>> summary(String contactId) async {
    final rows = await _client.rpc<List<dynamic>>(
      'contact_summary',
      params: <String, Object?>{'p_contact_id': contactId},
    );
    return rows
        .cast<Map<String, dynamic>>()
        .map(ContactFarmSummary.fromRow)
        .toList(growable: false);
  }

  Future<List<SupplierFeedPrice>> supplierFeedPrices(String contactId) async {
    final rows = await _client.rpc<List<dynamic>>(
      'supplier_feed_prices',
      params: <String, Object?>{'p_contact_id': contactId},
    );
    return rows
        .cast<Map<String, dynamic>>()
        .map(SupplierFeedPrice.fromRow)
        .toList(growable: false);
  }

  Future<List<Sale>> sales(String contactId, {int limit = 100}) async {
    final rows = await _client
        .from('sales')
        .select()
        .eq('contact_id', contactId)
        .order('occurred_on', ascending: false)
        .limit(limit);
    return rows.map(Sale.fromRow).toList(growable: false);
  }

  Future<List<Expense>> expenses(String contactId, {int limit = 100}) async {
    final rows = await _client
        .from('expenses')
        .select('*, attachments(id)')
        .eq('contact_id', contactId)
        .order('incurred_on', ascending: false)
        .limit(limit);
    return rows.map(Expense.fromRow).toList(growable: false);
  }

  /// Dernier prix pratiqué avec ce client pour ce type de vente.
  Future<double?> lastUnitPrice(String contactId, SaleType type) async {
    final row = await _client
        .from('sales')
        .select('unit_price')
        .eq('contact_id', contactId)
        .eq('sale_type', type.wireName)
        .eq('status', 'confirmed')
        .order('occurred_on', ascending: false)
        .order('created_at', ascending: false)
        .limit(1)
        .maybeSingle();
    return (row?['unit_price'] as num?)?.toDouble();
  }

  /// Rattache une vente ou une dépense déjà saisie, même mois clos.
  Future<void> linkSale(String saleId, String? contactId) => _client
      .from('sales')
      .update(<String, Object?>{'contact_id': contactId})
      .eq('id', saleId);

  Future<void> linkExpense(String expenseId, String? contactId) => _client
      .from('expenses')
      .update(<String, Object?>{'contact_id': contactId})
      .eq('id', expenseId);

  // --- Relance (ADR-050) ----------------------------------------------

  /// Ventes du client pas encore soldées. La RLS les borne aux fermes du
  /// membre, comme le montant que la base enregistrera.
  Future<List<UnpaidSale>> unpaidSales(String contactId) async {
    final rows = await _client
        .from('sale_balances')
        .select('farm_id, occurred_on, outstanding_amount, currency')
        .eq('contact_id', contactId)
        .gt('outstanding_amount', 0)
        .order('occurred_on');
    return rows.map(UnpaidSale.fromRow).toList(growable: false);
  }

  /// Écrit la trace. [operationId] rend un second appui inerte.
  Future<ReceivableReminder> recordReminder({
    required String contactId,
    required ReminderChannel channel,
    required String operationId,
  }) async {
    final rows = await _client.rpc<List<dynamic>>(
      'record_receivable_reminder',
      params: <String, Object?>{
        'p_contact_id': contactId,
        'p_channel': channel.wireName,
        'p_operation_id': operationId,
      },
    );
    final row = rows.cast<Map<String, dynamic>>().single;
    return ReceivableReminder.fromRow(<String, dynamic>{
      ...row,
      'contact_id': contactId,
      'channel': channel.wireName,
    });
  }

  /// La dernière relance de chaque client, avec le nom de son auteur.
  ///
  /// Les 500 plus récentes suffisent : une relance plus ancienne ne
  /// déclenche plus l’avertissement des 24 heures.
  Future<Map<String, ReceivableReminder>> lastReminders() async {
    final rows = await _client
        .from('receivable_reminders')
        .select()
        .order('created_at', ascending: false)
        .limit(500);

    final latest = <String, Map<String, dynamic>>{};
    for (final row in rows) {
      latest.putIfAbsent(row['contact_id'] as String, () => row);
    }

    final authorIds = latest.values
        .map((r) => r['created_by'] as String?)
        .nonNulls
        .toSet()
        .toList(growable: false);
    final names = <String, String>{};
    if (authorIds.isNotEmpty) {
      final profiles = await _client
          .from('profiles')
          .select('id, full_name')
          .inFilter('id', authorIds);
      for (final p in profiles) {
        final name = (p['full_name'] as String?)?.trim();
        if (name != null && name.isNotEmpty) names[p['id'] as String] = name;
      }
    }

    return <String, ReceivableReminder>{
      for (final entry in latest.entries)
        entry.key: ReceivableReminder.fromRow(
          entry.value,
          authorName: names[entry.value['created_by']],
        ),
    };
  }
}

String? _blankToNull(String? value) {
  final trimmed = value?.trim();
  return trimmed == null || trimmed.isEmpty ? null : trimmed;
}
