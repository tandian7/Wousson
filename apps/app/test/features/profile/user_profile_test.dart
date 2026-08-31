import 'package:flutter_test/flutter_test.dart';
import 'package:wousson/features/profile/domain/user_profile.dart';

/// Le decoupage nom / prenom.
///
/// `profiles` ne porte qu'une colonne `full_name`. La feuille d'edition
/// saisit les deux champs separement puis les joint ; l'affichage les
/// redecoupe. Ce test fige l'aller-retour, et nomme la limite connue.
UserProfile withName(String? fullName) =>
    UserProfile(id: 'u1', fullName: fullName);

void main() {
  test('un nom simple se decoupe en prenom puis nom', () {
    final profile = withName('Mamadou Diallo');

    expect(profile.firstName, 'Mamadou');
    expect(profile.lastName, 'Diallo');
  });

  test('un nom compose reste entier du cote du nom', () {
    // Le patronyme peut tenir en plusieurs mots : « Diallo Barry » ne se
    // coupe pas.
    final profile = withName('Mamadou Diallo Barry');

    expect(profile.firstName, 'Mamadou');
    expect(profile.lastName, 'Diallo Barry');
  });

  test('un seul mot est un prenom, pas un nom tronque', () {
    final profile = withName('Mamadou');

    expect(profile.firstName, 'Mamadou');
    expect(profile.lastName, '');
  });

  test('un nom absent ne produit pas de chaine vide trompeuse', () {
    expect(withName(null).firstName, isNull);
    expect(withName(null).lastName, isNull);
    expect(withName('   ').firstName, isNull);
  });

  test('la saisie et l affichage font un aller-retour', () {
    const prenom = 'Fatoumata';
    const nom = 'Camara';

    final joined = UserProfile.joinName(prenom, nom);
    final profile = withName(joined);

    expect(joined, 'Fatoumata Camara');
    expect(profile.firstName, prenom);
    expect(profile.lastName, nom);
  });

  test('un champ vide ne laisse pas d espace en trop', () {
    expect(UserProfile.joinName('Mamadou', ''), 'Mamadou');
    expect(UserProfile.joinName('', 'Diallo'), 'Diallo');
    expect(UserProfile.joinName('  Mamadou ', ' Diallo '), 'Mamadou Diallo');
    expect(UserProfile.joinName('', ''), '');
  });

  test('un prenom compose retombe du cote du nom', () {
    // LIMITE CONNUE, ecrite pour qu'elle ne surprenne pas : une seule
    // colonne ne peut pas porter deux champs sans ambiguite. La corriger
    // demande `first_name` et `last_name` en base.
    final profile = withName(UserProfile.joinName('Jean Baptiste', 'Diallo'));

    expect(profile.firstName, 'Jean');
    expect(profile.lastName, 'Baptiste Diallo');
  });
}
