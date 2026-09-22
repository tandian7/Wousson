import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wousson/core/i18n/l10n.dart';
import 'package:wousson/features/finance/domain/amount_entry.dart';
import 'package:wousson/shared/models/measurement_unit.dart';

/// La regle de trois d'une vente, et ce qu'elle coute en arrondi.
///
/// Ces cas existent parce qu'un ecart de quelques centimes sur un prix
/// unitaire ne se voit pas a la relecture, et qu'une creance calculee
/// dessus ne se solde jamais tout a fait.
void main() {
  group('Deux champs suffisent, le troisième se déduit', () {
    test('quantité et prix unitaire donnent le total', () {
      const entry = AmountEntry(quantity: 12, unitPrice: 20000, total: null);

      expect(entry.derive(AmountField.quantity).total, 240000);
      expect(entry.derive(AmountField.unitPrice).total, 240000);
    });

    test('quantité et total donnent le prix unitaire', () {
      const entry = AmountEntry(quantity: 12, unitPrice: null, total: 240000);

      expect(entry.derive(AmountField.total).unitPrice, 20000);
    });

    test('prix unitaire et total donnent la quantité', () {
      const entry = AmountEntry(
        quantity: null,
        unitPrice: 20000,
        total: 240000,
      );

      expect(entry.derive(AmountField.total).quantity, 12);
    });

    test('le champ modifie n’est jamais réécrit', () {
      // Sinon la saisie devient impossible : taper « 1 » puis « 2 » pour
      // faire douze verrait le premier chiffre remplace avant le second.
      const entry = AmountEntry(quantity: 12, unitPrice: 20000, total: 999);

      final after = entry.derive(AmountField.total);
      expect(after.total, 999, reason: 'le total tape reste tel quel');
      expect(after.unitPrice, isNot(20000), reason: 'c’est le prix qui plié');
    });

    test('un champ vide ne declenche aucun calcul', () {
      const entry = AmountEntry.empty();

      expect(entry.derive(AmountField.quantity), entry);
      expect(entry.derive(AmountField.total), entry);
    });

    test('quand tout est connu, c’est le PRIX qui plié, pas la quantité', () {
      // La quantite est un fait compte sur le terrain ; le prix est une
      // negociation. Recalculer la quantite depuis un montant inventerait
      // des alveoles que personne n'a comptees.
      const entry = AmountEntry(quantity: 12, unitPrice: 20000, total: 300000);

      final after = entry.derive(AmountField.total);
      expect(after.quantity, 12);
      expect(after.unitPrice, 25000);
    });
  });

  group('Le total enregistre n’est pas toujours le total saisi', () {
    test('une division qui ne tombe pas juste laisse un écart', () {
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

    test('une division juste ne signale aucun écart', () {
      const typed = AmountEntry(quantity: 12, unitPrice: null, total: 240000);
      final derived = typed.derive(AmountField.total);

      expect(derived.hasDrift, isFalse);
      expect(derived.storedTotal, 240000);
    });

    test('sans quantité ni prix, aucun total n’est invente', () {
      // Zero laisserait croire a une vente gratuite.
      const entry = AmountEntry(quantity: null, unitPrice: 500, total: null);

      expect(entry.storedTotal, isNull);
      expect(entry.hasDrift, isFalse);
    });
  });

  group('Une quantité se lit avec son unité, et rien de plus', () {
    final fr = lookupAppLocalizations(const Locale('fr'));
    final en = lookupAppLocalizations(const Locale('en'));

    test('les alvéoles ne se traduisent pas en œufs', () {
      // La ferme vend des alveoles et les compte en alveoles. Ajouter
      // « soit 360 oeufs » obligerait le lecteur a choisir lequel des deux
      // nombres est celui qu'on lui demande.
      expect(MeasurementUnit.describe(12, 'alveole', fr), '12 alvéoles');
      expect(
        MeasurementUnit.describe(12, 'alveole', fr),
        isNot(contains('oeuf')),
      );
    });

    test('le singulier est respecte', () {
      expect(MeasurementUnit.describe(1, 'alveole', fr), '1 alvéole');
      expect(MeasurementUnit.describe(1, 'poule', fr), '1 poule');
    });

    test('en anglais, zéro et les décimales prennent le pluriel', () {
      // « 0 alveole » en francais, « 0 trays » en anglais : la regle du
      // pluriel change avec la langue, pas seulement le mot.
      expect(MeasurementUnit.describe(1, 'alveole', en), '1 tray');
      expect(MeasurementUnit.describe(0, 'alveole', en), '0 trays');
      expect(MeasurementUnit.describe(0, 'alveole', fr), '0 alvéole');
      expect(MeasurementUnit.describe(12, 'poule', en), '12 hens');
    });

    test('une unité inconnue s’affiche telle quelle', () {
      // Un article cree avant cette liste peut porter « cartons ». Il doit
      // rester lisible, pas etre remplace en silence.
      expect(MeasurementUnit.describe(4, 'cartons', fr), '4 cartons');
    });

    test('une unité inconnue reste sélectionnable', () {
      final options = MeasurementUnit.optionsWith('cartons');

      expect(options.first, 'cartons');
      expect(options, contains(MeasurementUnit.kilogram.wireName));
    });

    test('une unité connue n’est pas dupliquée dans la liste', () {
      final options = MeasurementUnit.optionsWith('kg');

      expect(options.where((o) => o == 'kg').length, 1);
    });
  });
}
