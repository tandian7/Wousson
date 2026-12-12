import '../../../core/i18n/l10n.dart';
import '../../../shared/models/measurement_unit.dart';
import '../../../shared/utils/french_number.dart';
import '../../../shared/utils/list_date.dart';

/// Un niveau de stock sans son unite : « 340 », « 12,50 ».
///
/// Meme arrondi que [MeasurementUnit.describe]. Deux ecritures differentes
/// du meme stock feraient douter de celui qui a raison.
String formatStockAmount(double quantity) => formatQuantity(quantity);

/// L'unite telle qu'elle suit un nombre : « kg », « litres », « alveoles ».
///
/// `inventory_items.unit` est un texte libre : une valeur absente de la
/// liste est rendue telle quelle plutot que remplacee.
String stockUnitLabel(String unit, AppLocalizations l) =>
    MeasurementUnit.fromWire(unit)?.pluralIn(l).toLowerCase() ?? unit;

/// « 02/09/2025 ».
String formatStockDate(DateTime date) =>
    '${_pad(date.day)}/${_pad(date.month)}/${date.year}';

/// « 02/09/2025 10:30 ».
///
/// L'HEURE VIENT DE `created_at`, jamais de `occurred_on` qui est une date
/// nue : afficher « 00:00 » pour un achat saisi l'apres-midi donnerait une
/// heure fausse a une minute pres, ce qui est pire qu'aucune heure.
String formatStockDateTime(DateTime moment) =>
    '${formatStockDate(moment)} ${_pad(moment.hour)}:${_pad(moment.minute)}';

/// « 02/09 », pour une colonne etroite ; l'annee s'ajoute quand ce n'est
/// pas celle en cours.
String formatShortDate(DateTime date) => formatListDate(date);

String _pad(int value) => value.toString().padLeft(2, '0');
