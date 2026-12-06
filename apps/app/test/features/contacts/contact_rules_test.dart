import 'package:flutter_test/flutter_test.dart';
import 'package:wousson/features/contacts/domain/contact.dart';

Contact _contact(String name, {String? phone}) => Contact(
  id: name,
  organizationId: 'org',
  name: name,
  phone: phone,
  isCustomer: true,
  isSupplier: false,
);

void main() {
  group('recherche', () {
    test('« ibr » trouve Ibrâhîm, sans accents ni majuscules', () {
      expect(_contact('Ibrâhîm Camara').matches('ibr'), isTrue);
      expect(_contact('Ibrâhîm Camara').matches('IBRAHIM'), isTrue);
    });

    test('un mot du milieu du nom suffit', () {
      expect(_contact('Boutique Kaba').matches('kaba'), isTrue);
    });

    test('le téléphone se cherche par ses chiffres', () {
      final c = _contact('Kaba', phone: '+224622123456');
      expect(c.matches('622 12'), isTrue);
      expect(c.matches('999'), isFalse);
    });

    test('une recherche vide garde tout le monde', () {
      expect(_contact('Kaba').matches('  '), isTrue);
    });

    test('foldForSearch retire accents, majuscules et espaces superflus', () {
      expect(foldForSearch('  Œufs  Élevage ÇA '), 'oeufs elevage ca');
    });
  });

  group('téléphone', () {
    test('un numéro local reçoit l’indicatif du pays, sans son zéro', () {
      expect(normalizePhone('622 12 34 56', dialCode: '224'), '+224622123456');
      expect(normalizePhone('06 12 34 56 78', dialCode: '33'), '+33612345678');
    });

    test('00 vaut +', () {
      expect(normalizePhone('00224 622 12 34 56'), '+224622123456');
    });

    test('un numéro déjà international ne change pas', () {
      expect(
        normalizePhone('+224 622-12-34-56', dialCode: '33'),
        '+224622123456',
      );
    });

    test('sans indicatif connu, un numéro local est refusé', () {
      expect(normalizePhone('622123456'), isNull);
    });

    test('des lettres ou un numéro trop court sont refusés', () {
      expect(normalizePhone('+224abc'), isNull);
      expect(normalizePhone('+22412'), isNull);
    });

    test('un champ vide n’est pas une erreur : pas de numéro', () {
      expect(normalizePhone('   '), isNull);
      expect(isPhoneInputValid('   ', dialCode: '224'), isTrue);
      expect(isPhoneInputValid('12', dialCode: '224'), isFalse);
    });

    test('l’indicatif suit le pays de l’organisation', () {
      expect(dialCodeFor('GN'), '224');
      expect(dialCodeFor('FR'), '33');
      expect(dialCodeFor('ZZ'), isNull);
    });
  });
}
