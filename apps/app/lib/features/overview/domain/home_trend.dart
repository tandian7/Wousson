import '../../insights/domain/period_metrics.dart';

/// Variation d'une valeur par rapport a sa reference, en pour cent.
///
/// Null quand l'une manque ou que la reference vaut zero : un pourcentage
/// d'un zero n'existe pas, et l'inventer ferait un faux chiffre.
///
/// La reference est prise en valeur absolue. Une marge qui passe de
/// -6 500 000 a -7 310 000 a baisse : la variation doit etre negative,
/// alors que le simple quotient de deux negatifs la donnerait positive.
double? relativeChange(num? current, num? reference) {
  if (current == null || reference == null || reference == 0) return null;
  return (current - reference) / reference.abs() * 100;
}

/// [eggs] en alveoles pleines de 30, et le reste a l'unite.
///
/// Tire du total, pas des colonnes saisies : additionner les « a l'unite »
/// de chaque jour donnait « 850 alveoles et 412 oeufs ».
({int trays, int units}) asTrays(int eggs) =>
    (trays: eggs ~/ 30, units: eggs % 30);

/// La devise dans laquelle l'accueil lit l'argent : celle de l'organisation
/// si la ferme l'emploie, sinon la premiere par ordre alphabetique.
///
/// Les fonctions d'agregat rendent une ligne par devise que la ferme a
/// JAMAIS employee, piece annulee comprise. Sans la devise de
/// l'organisation, une seule depense en EUR saisie par erreur ferait
/// afficher « 0 EUR » a une ferme qui travaille en GNF.
String? homeCurrency(Iterable<String> used, String organizationCurrency) {
  final all = used.toSet();
  if (all.contains(organizationCurrency)) return organizationCurrency;
  return (all.toList()..sort()).firstOrNull;
}

/// Le dernier jour de [rows] ou une collecte existe, ou null.
///
/// LE DERNIER JOUR COLLECTE, PAS AUJOURD'HUI. Le matin, la collecte du jour
/// n'est pas encore faite : afficher « non calcule » jusqu'au soir
/// cacherait le chiffre d'hier, qui est celui qu'on veut lire.
int? lastCollectedIndex(List<ProductionMetrics> rows) {
  for (var i = rows.length - 1; i >= 0; i--) {
    if (rows[i].collectionDays > 0) return i;
  }
  return null;
}
