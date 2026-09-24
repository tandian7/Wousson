import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wousson/core/i18n/l10n.dart';
import 'package:wousson/features/documents/domain/legal_identity.dart';

/// L'identite legale de l'emetteur.
///
/// CE QUE CES TESTS FIGENT : une piece ne sort pas tant que l'emetteur n'est
/// pas identifiable. Un document qui aurait l'air officiel sans porter de
/// NIF est pire que pas de document, il donne au client une confiance que
/// l'administration ne lui rendra pas.
void main() {
  final fr = lookupAppLocalizations(const Locale('fr'));

  Map<String, dynamic> row({
    String? legalName,
    String? taxId,
    String? tradeRegister,
    String? address,
  }) => <String, dynamic>{
    'id': 'org-1',
    'name': 'Ferme de Kindia',
    'legal_name': legalName,
    'legal_form': null,
    'tax_id': taxId,
    'trade_register': tradeRegister,
    'tax_regime': null,
    'address': address,
    'phone': null,
    'contact_email': null,
  };

  test('une organisation nue est incomplète, et dit quoi demander', () {
    final identity = LegalIdentity.fromRow(row());

    expect(identity.isComplete, isFalse);
    expect(identity.missingIn(fr), <String>[
      'la raison sociale',
      'le NIF',
      'le RCCM',
      'l’adresse',
    ]);
  });

  test('les quatre mentions réunies rendent la pièce complète', () {
    final identity = LegalIdentity.fromRow(
      row(
        legalName: 'Ferme Avicole Kindia SARL',
        taxId: '123456789',
        tradeRegister: 'GN.KND.2026.B.00123',
        address: 'Route de Mamou, Kindia',
      ),
    );

    expect(identity.isComplete, isTrue);
    expect(identity.missingIn(fr), isEmpty);
  });

  // UNE CHAINE D'ESPACES N'EST PAS UNE MENTION. Sans ce nettoyage, un NIF
  // fait de deux espaces passerait pour renseigne et s'imprimerait vide.
  test('une mention faite d’espaces compte comme absente', () {
    final identity = LegalIdentity.fromRow(row(taxId: '   '));

    expect(identity.taxId, isNull);
    expect(identity.missingIn(fr), contains('le NIF'));
  });

  test('l’en-tête prend la raison sociale, et le nom d’usage à défaut', () {
    expect(LegalIdentity.fromRow(row()).headerName, 'Ferme de Kindia');
    expect(
      LegalIdentity.fromRow(row(legalName: 'Kindia SARL')).headerName,
      'Kindia SARL',
    );
  });

  // La requete et la lecture partagent une seule liste de colonnes : une
  // colonne ajoutee ici sans etre demandee la-bas rendrait `null` a jamais.
  test('les colonnes demandees couvrent tout ce qui est lu', () {
    final demandees = LegalIdentity.columns
        .split(',')
        .map((c) => c.trim())
        .toSet();

    expect(demandees, <String>{
      'id',
      'name',
      'legal_name',
      'legal_form',
      'tax_id',
      'trade_register',
      'tax_regime',
      'address',
      'phone',
      'contact_email',
    });
  });
}
