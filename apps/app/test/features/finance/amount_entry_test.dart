import 'package:flutter_test/flutter_test.dart';
import 'package:wousson/features/finance/domain/amount_entry.dart';
import 'package:wousson/shared/models/measurement_unit.dart';

/// La regle de trois d'une vente, et ce qu'elle coute en arrondi.
///
/// Ces cas existent parce qu'un ecart de quelques centimes sur un prix
/// unitaire ne se voit pas a la relecture, et qu'une creance calculee
/// dessus ne se solde jamais tout a fait.
void main() {
  group('Deux champs suffisent, le troisieme se deduit', () {
    test('quantite et prix unitaire donnent le total', () {
      const entry = AmountEntry(quantity: 12, unitPrice: 20000, total: null);

      expect(entry.derive(AmountField.quantity).total, 240000);
      expect(entry.derive(AmountField.unitPrice).total, 240000);
    });

    test('quantite et total donnent le prix unitaire', () {
      const entry = AmountEntry(quantity: 12, unitPrice: null, total: 240000);

      expect(entry.derive(AmountField.total).unitPrice, 20000);
    });

    test('prix unitaire et total donnent la quantite', () {
      const entry = AmountEntry(
        quantity: null,
        unitPrice: 20000,
        total: 240000,
      );

      expect(entry.derive(AmountField.total).quantity, 12);
    });

    test('le champ modifie n est jamais reecrit', () {
      // Sinon la saisie devient impossible : taper « 1 » puis « 2 » pour
      // faire douze verrait le premier chiffre remplace avant le second.
      const entry = AmountEntry(quantity: 12, unitPrice: 20000, total: 999);

      final after = entry.derive(AmountField.total);
      expect(after.total, 999, reason: 'le total tape reste tel quel');
      expect(after.unitPrice, isNot(20000), reason: 'c est le prix qui plie');
    });

    test('un champ vide ne declenche aucun calcul', () {
      const entry = AmountEntry.empty();

      expect(entry.derive(AmountField.quantity), entry);
      expect(entry.derive(AmountField.total), entry);
    });

    test('quand tout est connu, c est le PRIX qui plie, pas la quantite', () {
      // La quantite est un fait compte sur le terrain ; le prix est une
      // negociation. Recalculer la quantite depuis un montant inventerait
      // des alveoles que personne n'a comptees.
      const entry = AmountEntry(quantity: 12, unitPrice: 20000, total: 300000);

      final after = entry.derive(AmountField.total);
      expect(after.quantity, 12);
      expect(after.unitPrice, 25000);
    });
  });

  group('Le total enregistre n est pas toujours le total saisi', () {
    test('une division qui ne tombe pas juste laisse un ecart', () {
      // 100 000 pour 3 sacs : 33 333,33 l'unite, donc 99 999,99 au total.
      // `sales.total_amount` est GENEREE, PostgreSQL recalculera ce
      // produit-la, pas le montant tape.
      const typed = AmountEntry(quantity: 3, unitPrice: null, total: 100000);
      final derived = typed.derive(AmountField.total);

      expect(derived.unitPrice, 33333.33);
      expect(derived.storedTotal, closeTo(99999.99, 0.001));
      expect(derived.hasDrift, isTrue);
      expect(derived.drift, closeTo(0.01, 0.001));
    });

    test('une division juste ne signale aucun ecart', () {
      const typed = AmountEntry(quantity: 12, unitPrice: null, total: 240000);
      final derived = typed.derive(AmountField.total);

      expect(derived.hasDrift, isFalse);
      expect(derived.storedTotal, 240000);
    });

    test('sans quantite ni prix, aucun total n est invente', () {
      // Zero laisserait croire a une vente gratuite.
      const entry = AmountEntry(quantity: null, unitPrice: 500, total: null);

      expect(entry.storedTotal, isNull);
      expect(entry.hasDrift, isFalse);
    });
  });

  group('Une quantite se lit avec son unite, et rien de plus', () {
    test('les alveoles ne se traduisent pas en oeufs', () {
      // La ferme vend des alveoles et les compte en alveoles. Ajouter
      // « soit 360 oeufs » obligerait le lecteur a choisir lequel des deux
      // nombres est celui qu'on lui demande.
      expect(MeasurementUnit.describe(12, 'alveole'), '12 alveoles');
      expect(MeasurementUnit.describe(12, 'alveole'), isNot(contains('oeuf')));
    });

    test('le singulier est respecte', () {
      expect(MeasurementUnit.describe(1, 'alveole'), '1 alveole');
      expect(MeasurementUnit.describe(1, 'poule'), '1 poule');
    });

    test('une unite inconnue s affiche telle quelle', () {
      // Un article cree avant cette liste peut porter « cartons ». Il doit
      // rester lisible, pas etre remplace en silence.
      expect(MeasurementUnit.describe(4, 'cartons'), '4 cartons');
    });

    test('une unite inconnue reste selectionnable', () {
      final options = MeasurementUnit.optionsWith('cartons');

      expect(options.first, 'cartons');
      expect(options, contains(MeasurementUnit.kilogram.wireName));
    });

    test('une unite connue n est pas dupliquee dans la liste', () {
      final options = MeasurementUnit.optionsWith('kg');

      expect(options.where((o) => o == 'kg').length, 1);
    });
  });
}
