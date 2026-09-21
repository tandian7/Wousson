/// Mise en forme des nombres et des dates sur une piece imprimee.
///
/// POURQUOI PAS `formatAmount` DE `metric_widgets.dart` : cette fonction-la
/// vit dans la couche presentation, et le domaine ne remonte pas vers elle.
/// Les deux donnent le meme resultat ; c'est la seule duplication acceptee
/// ici, et elle evite qu'un fichier de domaine importe des widgets.
library;

/// « 1 350 000 GNF ». Sans decimale : le franc guineen n'en a pas d'usage,
/// et « 1 350 000,00 » sur une facture guineenne fait etranger.
String formatDocumentAmount(double value, String currency) {
  final negative = value < 0;
  final digits = value.abs().round().toString();
  final buffer = StringBuffer();

  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) buffer.write(' ');
    buffer.write(digits[i]);
  }

  return '${negative ? '-' : ''}$buffer $currency';
}

/// Une quantite, sans decimale inutile : « 12 », « 12,5 », et non « 12.0 ».
String formatDocumentQuantity(double value) {
  if (value == value.roundToDouble()) return value.round().toString();
  return value
      .toStringAsFixed(3)
      .replaceFirst(RegExp(r'0+$'), '')
      .replaceFirst(RegExp(r'\.$'), '')
      .replaceFirst('.', ',');
}

/// « 03/09/2026 ». Jour, mois, annee : l'ordre lu en Guinee.
String formatDocumentDate(DateTime date) =>
    '${date.day.toString().padLeft(2, '0')}/'
    '${date.month.toString().padLeft(2, '0')}/${date.year}';
