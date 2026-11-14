/// Pilotage de la plateforme, tel que `platform_dashboard()` le rend.
///
/// Des comptages et les règlements d'abonnement de Wousson. Aucune valeur
/// d'exploitation n'y figure (ADR-026, ADR-040).
class PlatformDashboard {
  const PlatformDashboard({
    required this.customers,
    required this.subscriptions,
    required this.revenue,
    required this.refunds,
    required this.months,
    required this.usage,
    required this.recentPayments,
  });

  factory PlatformDashboard.fromJson(Map<String, Object?> json) {
    return PlatformDashboard(
      customers: CustomerCounts.fromJson(_map(json['customers'])),
      subscriptions: SubscriptionCounts.fromJson(_map(json['subscriptions'])),
      revenue: _list(json['revenue']).map(CurrencyRevenue.fromJson).toList(),
      refunds: _int(json['refunds']),
      months: _list(json['months']).map(DashboardMonth.fromJson).toList(),
      usage: UsageCounts.fromJson(_map(json['usage_30d'])),
      recentPayments: _list(
        json['recent_payments'],
      ).map(RecentPayment.fromJson).toList(),
    );
  }

  final CustomerCounts customers;
  final SubscriptionCounts subscriptions;

  /// Une ligne par devise encaissée. Rien n'est converti.
  final List<CurrencyRevenue> revenue;
  final int refunds;

  /// Douze mois, du plus ancien au mois en cours, vides compris.
  final List<DashboardMonth> months;
  final UsageCounts usage;
  final List<RecentPayment> recentPayments;
}

class CustomerCounts {
  const CustomerCounts({
    required this.total,
    required this.new30d,
    required this.newPrevious30d,
    required this.activated,
    required this.active7d,
    required this.active30d,
    required this.paying,
    required this.farms,
    required this.members,
  });

  factory CustomerCounts.fromJson(Map<String, Object?> json) => CustomerCounts(
    total: _int(json['total']),
    new30d: _int(json['new_30d']),
    newPrevious30d: _int(json['new_previous_30d']),
    activated: _int(json['activated']),
    active7d: _int(json['active_7d']),
    active30d: _int(json['active_30d']),
    paying: _int(json['paying']),
    farms: _int(json['farms']),
    members: _int(json['members']),
  );

  final int total;
  final int new30d;
  final int newPrevious30d;

  /// Une première collecte enregistrée.
  final int activated;
  final int active7d;
  final int active30d;
  final int paying;
  final int farms;
  final int members;
}

class SubscriptionCounts {
  const SubscriptionCounts({
    required this.trialing,
    required this.active,
    required this.pastDue,
    required this.locked,
    required this.none,
    required this.trialsEnding7d,
    required this.cancelling,
  });

  factory SubscriptionCounts.fromJson(Map<String, Object?> json) =>
      SubscriptionCounts(
        trialing: _int(json['trialing']),
        active: _int(json['active']),
        pastDue: _int(json['past_due']),
        locked: _int(json['locked']),
        none: _int(json['none']),
        trialsEnding7d: _int(json['trials_ending_7d']),
        cancelling: _int(json['cancelling']),
      );

  final int trialing;
  final int active;
  final int pastDue;

  /// En lecture seule : essai échu, impayé, résilié.
  final int locked;
  final int none;
  final int trialsEnding7d;
  final int cancelling;
}

class CurrencyRevenue {
  const CurrencyRevenue({
    required this.currency,
    required this.total,
    required this.payments,
    required this.thisMonth,
    required this.lastMonth,
    required this.mrr,
  });

  factory CurrencyRevenue.fromJson(Map<String, Object?> json) =>
      CurrencyRevenue(
        currency: json['currency'] as String? ?? '',
        total: _double(json['total']),
        payments: _int(json['payments']),
        thisMonth: _double(json['this_month']),
        lastMonth: _double(json['last_month']),
        mrr: _double(json['mrr']),
      );

  final String currency;
  final double total;
  final int payments;
  final double thisMonth;
  final double lastMonth;

  /// Revenu mensuel récurrent.
  final double mrr;
}

class DashboardMonth {
  const DashboardMonth({
    required this.month,
    required this.signups,
    required this.revenue,
  });

  factory DashboardMonth.fromJson(Map<String, Object?> json) {
    final parts = (json['month'] as String? ?? '').split('-');
    return DashboardMonth(
      month: DateTime(
        int.tryParse(parts.first) ?? 1970,
        parts.length > 1 ? int.tryParse(parts[1]) ?? 1 : 1,
      ),
      signups: _int(json['signups']),
      revenue: <String, double>{
        for (final entry in _map(json['revenue']).entries)
          entry.key: _double(entry.value),
      },
    );
  }

  final DateTime month;
  final int signups;

  /// Encaissé dans le mois, par devise. Une devise absente vaut zéro.
  final Map<String, double> revenue;
}

class UsageCounts {
  const UsageCounts({
    required this.collections,
    required this.livestockEvents,
    required this.inventoryMovements,
    required this.sales,
    required this.expenses,
  });

  factory UsageCounts.fromJson(Map<String, Object?> json) => UsageCounts(
    collections: _int(json['collections']),
    livestockEvents: _int(json['livestock_events']),
    inventoryMovements: _int(json['inventory_movements']),
    sales: _int(json['sales']),
    expenses: _int(json['expenses']),
  );

  final int collections;
  final int livestockEvents;
  final int inventoryMovements;
  final int sales;
  final int expenses;
}

class RecentPayment {
  const RecentPayment({
    required this.organization,
    required this.amount,
    required this.currency,
    required this.settledAt,
  });

  factory RecentPayment.fromJson(Map<String, Object?> json) => RecentPayment(
    organization: json['organization'] as String? ?? '',
    amount: _double(json['amount']),
    currency: json['currency'] as String? ?? '',
    settledAt: DateTime.tryParse(json['settled_at'] as String? ?? ''),
  );

  final String organization;
  final double amount;
  final String currency;
  final DateTime? settledAt;
}

int _int(Object? value) => (value as num?)?.toInt() ?? 0;

double _double(Object? value) => switch (value) {
  final num n => n.toDouble(),
  final String s => double.tryParse(s) ?? 0,
  _ => 0,
};

Map<String, Object?> _map(Object? value) =>
    value is Map ? value.cast<String, Object?>() : const <String, Object?>{};

List<Map<String, Object?>> _list(Object? value) => value is List
    ? value.whereType<Map<dynamic, dynamic>>().map(_map).toList()
    : const <Map<String, Object?>>[];
