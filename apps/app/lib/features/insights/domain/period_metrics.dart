import 'package:flutter/foundation.dart';

/// Ce que les fonctions d'agregat renvoient, une ligne par periode.
///
/// Quatre dimensions, quatre formes. Les regrouper en une seule classe
/// fourre-tout obligerait chaque ecran a savoir quels champs sont
/// renseignes, et un jour l'un d'eux lirait un zero pour une absence.
///
/// Voir `docs/architecture/ADR-010-suivi-par-periode.md`.

/// Bornes d'une periode, communes aux quatre dimensions.
@immutable
class PeriodBounds {
  const PeriodBounds({required this.start, required this.end});

  factory PeriodBounds.fromRow(Map<String, dynamic> row) => PeriodBounds(
    start: DateTime.parse(row['period_start'] as String),
    end: DateTime.parse(row['period_end'] as String),
  );

  final DateTime start;
  final DateTime end;
}

/// Production d'oeufs sur une periode.
@immutable
class ProductionMetrics {
  const ProductionMetrics({
    required this.period,
    required this.totalEggs,
    required this.trays,
    required this.units,
    required this.broken,
    required this.dirty,
    required this.collectionDays,
    this.layingRatePercent,
  });

  factory ProductionMetrics.fromRow(Map<String, dynamic> row) =>
      ProductionMetrics(
        period: PeriodBounds.fromRow(row),
        totalEggs: _int(row['total_eggs']),
        trays: _int(row['trays']),
        units: _int(row['units']),
        broken: _int(row['broken']),
        dirty: _int(row['dirty']),
        collectionDays: _int(row['collection_days']),
        layingRatePercent: _double(row['laying_rate_percent']),
      );

  final PeriodBounds period;
  final int totalEggs;
  final int trays;
  final int units;
  final int broken;
  final int dirty;

  /// Nombre de jours effectivement saisis dans la periode.
  ///
  /// Distingue « aucune ponte » de « personne n'a compte ». Sans lui, un
  /// mois a zero oeuf serait indiscernable d'un mois ou personne n'a saisi
  /// et les deux appellent des reactions opposees.
  final int collectionDays;

  /// Null quand l'effectif de la periode est nul : un taux n'existe pas
  /// sans poule, et « 0 % » laisserait croire a une catastrophe.
  final double? layingRatePercent;

  /// Alveoles completes produites sur la periode.
  double get traysProduced => totalEggs / 30;

  /// Part des oeufs perdus, casses ou sales.
  double? get lossRatePercent =>
      totalEggs == 0 ? null : (broken + dirty) / totalEggs * 100;
}

/// Mouvements de cheptel sur une periode.
@immutable
class LivestockMetrics {
  const LivestockMetrics({
    required this.period,
    required this.arrivals,
    required this.mortalities,
    required this.cullings,
    required this.transfersIn,
    required this.transfersOut,
    required this.closingCount,
    this.layingStarts = 0,
    this.mortalityRatePercent,
  });

  factory LivestockMetrics.fromRow(Map<String, dynamic> row) =>
      LivestockMetrics(
        period: PeriodBounds.fromRow(row),
        arrivals: _int(row['arrivals']),
        mortalities: _int(row['mortalities']),
        cullings: _int(row['cullings']),
        transfersIn: _int(row['transfers_in']),
        transfersOut: _int(row['transfers_out']),
        layingStarts: _int(row['laying_starts']),
        closingCount: _int(row['closing_count']),
        mortalityRatePercent: _double(row['mortality_rate_percent']),
      );

  final PeriodBounds period;
  final int arrivals;
  final int mortalities;
  final int cullings;
  final int transfersIn;
  final int transfersOut;

  /// Poussins mis en ponte, comptes une fois quelle que soit la categorie.
  final int layingStarts;

  /// Effectif a la fin de la periode. Un ETAT, pas un flux : additionner
  /// les effectifs de douze mois n'aurait aucun sens.
  final int closingCount;

  /// Morts / (effectif de debut + entrees de la periode). Null sans bete.
  final double? mortalityRatePercent;
}

/// Aliment consomme et achete sur une periode.
@immutable
class FeedMetrics {
  const FeedMetrics({
    required this.period,
    required this.consumed,
    required this.purchased,
    required this.henDays,
    this.perHenPerDay,
  });

  factory FeedMetrics.fromRow(Map<String, dynamic> row) => FeedMetrics(
    period: PeriodBounds.fromRow(row),
    consumed: _double(row['consumed']) ?? 0,
    purchased: _double(row['purchased']) ?? 0,
    henDays: _int(row['hen_days']),
    perHenPerDay: _double(row['per_hen_per_day']),
  );

  final PeriodBounds period;

  /// En unite de stock de l'article : kilos, sacs, litres.
  final double consumed;
  final double purchased;

  /// Somme des effectifs quotidiens. Denominateur juste d'un ratio « par
  /// poule et par jour » quand l'effectif bouge en cours de periode.
  final int henDays;

  /// Consommation par poule et par jour. Null sans poule.
  ///
  /// CLAUDE.md donne 120 g/jour/poule comme ordre de grandeur. C'est le
  /// ratio REEL : l'ecart avec la theorie signale un gaspillage, un vol ou
  /// une erreur de saisie.
  final double? perHenPerDay;
}

/// Finances d'une periode, POUR UNE DEVISE.
///
/// `docs/finance-billing.md` interdit d'additionner deux devises. Une
/// ferme qui en emploie deux produit donc deux lignes par periode, et
/// l'ecran les affiche separement plutot que d'inventer un total.
@immutable
class FinanceMetrics {
  const FinanceMetrics({
    required this.period,
    required this.currency,
    required this.expenses,
    required this.sales,
    required this.collected,
    required this.margin,
  });

  factory FinanceMetrics.fromRow(Map<String, dynamic> row) => FinanceMetrics(
    period: PeriodBounds.fromRow(row),
    currency: row['currency'] as String,
    expenses: _double(row['expenses']) ?? 0,
    sales: _double(row['sales']) ?? 0,
    collected: _double(row['collected']) ?? 0,
    margin: _double(row['margin']) ?? 0,
  );

  final PeriodBounds period;
  final String currency;

  /// Ecritures CONFIRMEES seulement. Un brouillon n'est pas une depense.
  final double expenses;
  final double sales;

  /// Ce qui est reellement entre en caisse. L'ecart avec [sales] est la
  /// creance : une ferme peut vendre beaucoup et n'etre jamais payee.
  final double collected;

  final double margin;

  /// Part des ventes encore due.
  double? get receivableRatio =>
      sales == 0 ? null : (sales - collected) / sales;
}

/// Cout de production par alveole, sur une periode et pour une devise.
///
/// Regle fondatrice de CLAUDE.md : accessible en moins de trois clics.
///
/// L'ALIMENT COMPTE QUAND IL SORT DU STOCK (ADR-045), valorise au cout
/// moyen de ses entrees. Son achat est du stock : il reste dans
/// [expenses], la caisse, et sort du cout.
@immutable
class ProductionCostMetrics {
  const ProductionCostMetrics({
    required this.period,
    required this.currency,
    required this.expenses,
    required this.totalEggs,
    required this.traysProduced,
    this.rearingCost = 0,
    this.costPerTray,
    this.feedPurchases = 0,
    this.feedCost = 0,
    this.otherCosts = 0,
    this.productionCost = 0,
    this.unvaluedFeed = 0,
    this.sales = 0,
    this.operatingMargin = 0,
  });

  factory ProductionCostMetrics.fromRow(Map<String, dynamic> row) =>
      ProductionCostMetrics(
        period: PeriodBounds.fromRow(row),
        currency: row['currency'] as String,
        expenses: _double(row['expenses']) ?? 0,
        rearingCost: _double(row['rearing_cost']) ?? 0,
        totalEggs: _int(row['total_eggs']),
        traysProduced: _double(row['trays_produced']) ?? 0,
        costPerTray: _double(row['cost_per_tray']),
        feedPurchases: _double(row['feed_purchases']) ?? 0,
        feedCost: _double(row['feed_cost']) ?? 0,
        otherCosts: _double(row['other_costs']) ?? 0,
        productionCost: _double(row['production_cost']) ?? 0,
        unvaluedFeed: _double(row['unvalued_feed']) ?? 0,
        sales: _double(row['sales']) ?? 0,
        operatingMargin: _double(row['operating_margin']) ?? 0,
      );

  final PeriodBounds period;
  final String currency;

  /// Toutes les depenses confirmees, elevage et achats d'aliment compris :
  /// la caisse.
  final double expenses;

  /// Achats d'aliment de la periode, entres en stock et hors du cout.
  final double feedPurchases;

  /// Aliment pondeuses et commun sorti du stock, valorise.
  final double feedCost;

  /// Depenses pondeuses et communes hors achat d'aliment.
  final double otherCosts;

  /// [feedCost] + [otherCosts] : ce que portent les alveoles.
  final double productionCost;

  /// Aliment sorti sans aucun prix d'entree connu, compte a zero.
  final double unvaluedFeed;

  final double sales;

  /// Ventes moins toutes les charges consommees, elevage compris.
  final double operatingMargin;

  /// Elevage des poussins : leur aliment consomme et leurs depenses, hors
  /// du cout par alveole.
  ///
  /// TODO(PRODUCTION): non amorti sur le cycle de ponte, voir ADR-021.
  final double rearingCost;

  final int totalEggs;
  final double traysProduced;

  /// Depenses pondeuses et communes, par alveole.
  ///
  /// Null, et non zero, quand rien n'a ete produit : un cout par alveole
  /// de zero laisserait croire a une production gratuite.
  final double? costPerTray;
}

int _int(Object? value) => (value as num?)?.toInt() ?? 0;

double? _double(Object? value) => switch (value) {
  null => null,
  final num n => n.toDouble(),
  // PostgreSQL rend les `numeric` sous forme de chaine pour ne pas perdre
  // de precision. Les lire comme des nombres directement donnerait `null`
  // en silence, donc un ecran vide sans erreur.
  final String s => double.tryParse(s),
  _ => null,
};
