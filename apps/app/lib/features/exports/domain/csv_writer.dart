import 'dart:convert';
import 'dart:typed_data';

import '../../../core/money/currency.dart';

/// CSV pour Excel en français (ADR-051) : point-virgule, UTF-8 avec BOM.
abstract final class CsvWriter {
  const CsvWriter._();

  static const String separator = ';';

  static final RegExp _number = RegExp(r'^-?\d+(,\d+)?$');

  /// Le fichier, BOM compris : sans lui, Excel lit l'UTF-8 comme du
  /// Windows-1252 et « Condé » devient « CondÃ© ».
  static Uint8List encode(List<List<String>> rows) {
    final text = rows.map((r) => r.map(cell).join(separator)).join('\r\n');
    return Uint8List.fromList(<int>[0xEF, 0xBB, 0xBF, ...utf8.encode(text)]);
  }

  /// Une valeur qui commence par `=`, `+`, `-` ou `@` deviendrait une
  /// formule chez le comptable : elle est précédée d'une apostrophe. Un
  /// montant négatif reste un nombre.
  static String cell(String value) {
    var v = value;
    if (v.isNotEmpty && !_number.hasMatch(v) && '=+-@\t\r'.contains(v[0])) {
      v = "'$v";
    }
    final quoted =
        v.contains(separator) ||
        v.contains('"') ||
        v.contains('\n') ||
        v.contains('\r');
    return quoted ? '"${v.replaceAll('"', '""')}"' : v;
  }

  /// Virgule décimale, sans séparateur de milliers : un tableur lit
  /// « 1 840 000 » comme du texte.
  static String amount(double value, String currency) =>
      value.toStringAsFixed(currencyDecimals(currency)).replaceFirst('.', ',');

  /// Une quantité : décimales seulement si elle en a.
  static String quantity(double value) {
    if (value == value.roundToDouble()) return value.toInt().toString();
    return value.toString().replaceFirst('.', ',');
  }

  /// JJ/MM/AAAA.
  static String date(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}/'
      '${d.month.toString().padLeft(2, '0')}/${d.year}';
}
