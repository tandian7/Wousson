import 'package:flutter_test/flutter_test.dart';
import 'package:wousson/features/finance/domain/egg_stock.dart';

void main() {
  test('au-delà du stock, la vente est arrêtée avant l’envoi', () {
    expect(exceedsEggStock(requested: 301, stock: 300), isTrue);
    expect(exceedsEggStock(requested: 300, stock: 300), isFalse);
    expect(exceedsEggStock(requested: 1, stock: -30), isTrue);
  });

  test('sans stock lu ni quantité en œufs, rien n’est arrêté', () {
    expect(exceedsEggStock(requested: null, stock: 0), isFalse);
    expect(exceedsEggStock(requested: 30, stock: null), isFalse);
  });
}
