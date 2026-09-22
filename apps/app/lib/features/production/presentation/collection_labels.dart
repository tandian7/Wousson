import '../../../core/i18n/l10n.dart';
import '../../../shared/utils/french_number.dart';
import '../domain/egg_collection.dart';

/// « 12 alvéoles et 4 œufs, 3 cassés, 1 sales ».
///
/// UNE SEULE ECRITURE pour la collecte du jour, l'historique et la carte
/// « déjà enregistrée » : trois phrases qui divergent feraient douter de
/// celle qui dit vrai.
String collectionBreakdown(EggCollection c, AppLocalizations l) {
  final buffer = StringBuffer(l.prodTraysAndUnits(c.trays, c.units));
  if (c.broken > 0) buffer.write(l.prodBrokenSuffix(c.broken));
  if (c.dirty > 0) buffer.write(l.prodDirtySuffix(c.dirty));
  return buffer.toString();
}

/// « 1 234 œufs », « 1,234 eggs ».
String eggCount(int eggs, AppLocalizations l) =>
    l.prodEggs(formatInteger(eggs));

/// « 02/09 ». Jour, puis mois : l'ordre est le même en anglais britannique.
String shortDate(DateTime date) =>
    '${date.day.toString().padLeft(2, '0')}/'
    '${date.month.toString().padLeft(2, '0')}';

/// « Septembre 2026 » : un titre commence par une majuscule, même quand
/// le mois français n'en porte pas.
String capitalized(String text) =>
    text.isEmpty ? text : '${text[0].toUpperCase()}${text.substring(1)}';
