import 'package:supabase_flutter/supabase_flutter.dart' as supabase;

import '../../finance/domain/finance.dart';

/// Les écritures d'une période, telles que la base les rend.
typedef Ledger = ({
  List<Sale> sales,
  List<Payment> payments,
  List<Expense> expenses,

  /// Ventes plus anciennes que la période, citées par un encaissement de
  /// la période : elles nomment son client et sa ferme, sans être des
  /// lignes du CSV.
  List<Sale> earlierSales,
});

/// Lectures des exports (ADR-051). Aucune fonction serveur : la RLS du
/// responsable borne déjà tout à son organisation.
class ExportsRepository {
  const ExportsRepository(this._client);

  final supabase.SupabaseClient _client;

  /// Ventes, encaissements et dépenses non brouillons entre [from] et [to]
  /// inclus, toutes fermes.
  Future<Ledger> ledger(DateTime from, DateTime to) async {
    final start = _day(from);
    final end = _day(to);

    final results = await Future.wait(<Future<List<Map<String, dynamic>>>>[
      _client
          .from('sales')
          .select()
          .neq('status', 'draft')
          .gte('occurred_on', start)
          .lte('occurred_on', end),
      _client
          .from('payments')
          .select()
          .neq('status', 'draft')
          .gte('paid_on', start)
          .lte('paid_on', end),
      _client
          .from('expenses')
          .select()
          .neq('status', 'draft')
          .gte('incurred_on', start)
          .lte('incurred_on', end),
    ]);

    final sales = results[0].map(Sale.fromRow).toList(growable: false);
    final payments = results[1].map(Payment.fromRow).toList(growable: false);
    final expenses = results[2].map(Expense.fromRow).toList(growable: false);

    final known = sales.map((s) => s.id).toSet();
    final missing = payments
        .map((p) => p.saleId)
        .where((id) => !known.contains(id))
        .toSet()
        .toList(growable: false);
    final earlier = missing.isEmpty
        ? const <Sale>[]
        : (await _client.from('sales').select().inFilter('id', missing))
              .map(Sale.fromRow)
              .toList(growable: false);

    return (
      sales: sales,
      payments: payments,
      expenses: expenses,
      earlierSales: earlier,
    );
  }

  /// Ventes non soldées d'un client, dans les fermes du membre.
  Future<List<Map<String, dynamic>>> unpaidSales(String contactId) => _client
      .from('sale_balances')
      .select('farm_id, occurred_on, total_amount, paid_amount, currency')
      .eq('contact_id', contactId)
      .gt('outstanding_amount', 0)
      .order('occurred_on');

  static String _day(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';
}
