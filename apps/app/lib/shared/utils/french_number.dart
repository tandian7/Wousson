/// Les nombres tels qu'ils se lisent en français : « 15 929 », « 0,06 ».
///
/// `toStringAsFixed` écrit à l'anglaise : « 15929 », « 0.06 ». Un éleveur
/// guinéen lit « 0.06 » comme une erreur de saisie, et « 15929 » oblige à
/// compter les chiffres. Tout nombre affiché passe donc par ici.
///
/// Les milliers se séparent par une espace, comme les montants de
/// `formatAmount` : deux écritures du même nombre feraient douter.
///
/// En anglais (ADR-022), la virgule sépare les milliers et le point les
/// décimales : « 15,929 », « 0.06 ». La langue est celle de l'interface,
/// posée dans `Intl.defaultLocale` par `LanguageController`.
library;

import 'package:intl/intl.dart';

/// L'interface est-elle en anglais ?
bool get englishNumbers => Intl.defaultLocale?.startsWith('en') ?? false;

/// « 15 929 ». Arrondi à l'unité.
String formatInteger(num value) {
  final negative = value < 0;
  final digits = value.abs().round().toString();
  return '${negative ? '-' : ''}${_group(digits)}';
}

/// « 0,06 », « 1 250,50 ». Toujours [fractionDigits] décimales : un taux
/// qui passe de « 0,1 » à « 0,12 » d'un jour à l'autre fait sauter la
/// colonne.
String formatDecimal(num value, int fractionDigits) {
  final fixed = value.abs().toStringAsFixed(fractionDigits);
  final parts = fixed.split('.');
  final whole = _group(parts.first);
  final negative = value < 0 && fixed.contains(RegExp('[1-9]'));
  final sign = negative ? '-' : '';
  final decimal = englishNumbers ? '.' : ',';
  return parts.length == 1 ? '$sign$whole' : '$sign$whole$decimal${parts[1]}';
}

/// Une quantité sans décimale inutile : « 340 », « 12,50 ».
///
/// Entière, elle s'écrit sans virgule ; sinon avec deux décimales, comme
/// un stock se pèse.
String formatQuantity(num value) => value == value.roundToDouble()
    ? formatInteger(value)
    : formatDecimal(value, 2);

/// Des alveoles produites : « 28 », « 28,5 ». Jamais arrondies a l'entier :
/// 855 oeufs font 28,5 alveoles, pas 29, et le coût par alveole se divise
/// par ce nombre-la.
String formatTrays(num value) {
  final tenth = (value * 10).round() / 10;
  return tenth == tenth.roundToDouble()
      ? formatInteger(tenth)
      : formatDecimal(tenth, 1);
}

String _group(String digits) {
  final buffer = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) {
      buffer.write(englishNumbers ? ',' : ' ');
    }
    buffer.write(digits[i]);
  }
  return buffer.toString();
}
