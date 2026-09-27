import 'package:flutter_test/flutter_test.dart';
import 'package:wousson/core/money/currency.dart';
import 'package:wousson/features/documents/domain/document_format.dart';
import 'package:wousson/features/insights/presentation/metric_widgets.dart';

/// Les centimes de l'euro et du dollar ne se perdent ni a l'affichage ni
/// a la reprise dans un champ (ADR-033).
void main() {
  test('les francs s’écrivent sans décimale', () {
    expect(formatAmount(1400000, 'GNF'), '1 400 000 GNF');
    expect(formatAmount(12500, 'XOF'), '12 500 XOF');
    expect(formatAmount(12500, 'XAF'), '12 500 XAF');
  });

  test('l’euro et le dollar gardent leurs centimes', () {
    expect(formatAmount(1250.5, 'EUR'), '1 250,50 EUR');
    expect(formatAmount(17, 'EUR'), '17,00 EUR');
    expect(formatAmount(0.99, 'USD'), '0,99 USD');
  });

  test('un code inconnu s’écrit comme avant, sans décimale', () {
    expect(formatAmount(1250.5, 'JPY'), '1 251 JPY');
  });

  test('une pièce imprimée garde les centimes', () {
    expect(formatDocumentAmount(1250.5, 'EUR'), '1 250,50 EUR');
    expect(formatDocumentAmount(-1200, 'USD'), '-1 200,00 USD');
    expect(formatDocumentAmount(-0.001, 'EUR'), '0,00 EUR');
    expect(formatDocumentAmount(3840000, 'GNF'), '3 840 000 GNF');
  });

  test('un champ reprend 12,50 EUR sans l’arrondir à 13', () {
    expect(amountInputText(12.5, 'EUR'), '12,50');
    expect(amountInputText(12, 'EUR'), '12');
    expect(amountInputText(1250000, 'GNF'), '1250000');
  });

  test('les cinq devises proposées', () {
    expect(Currency.values.map((c) => c.code), <String>[
      'GNF',
      'XOF',
      'XAF',
      'EUR',
      'USD',
    ]);
    expect(Currency.of('XOF'), Currency.xof);
    expect(Currency.of('JPY'), isNull);
  });
}
