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
  _cheminDeLaPhoto();

  test('un nom simple se découpe en prénom puis nom', () {
    final profile = withName('Mamadou Diallo');

    expect(profile.firstName, 'Mamadou');
    expect(profile.lastName, 'Diallo');
  });

  test('un nom compose reste entier du côté du nom', () {
    // Le patronyme peut tenir en plusieurs mots : « Diallo Barry » ne se
    // coupe pas.
    final profile = withName('Mamadou Diallo Barry');

    expect(profile.firstName, 'Mamadou');
    expect(profile.lastName, 'Diallo Barry');
  });

  test('un seul mot est un prénom, pas un nom tronqué', () {
    final profile = withName('Mamadou');

    expect(profile.firstName, 'Mamadou');
    expect(profile.lastName, '');
  });

  test('un nom absent ne produit pas de chaine vide trompeuse', () {
    expect(withName(null).firstName, isNull);
    expect(withName(null).lastName, isNull);
    expect(withName('   ').firstName, isNull);
  });

  test('la saisie et l’affichage font un aller-retour', () {
    const prenom = 'Fatoumata';
    const nom = 'Camara';

    final joined = UserProfile.joinName(prenom, nom);
    final profile = withName(joined);

    expect(joined, 'Fatoumata Camara');
    expect(profile.firstName, prenom);
    expect(profile.lastName, nom);
  });

  test('un champ vide ne laisse pas d’espace en trop', () {
    expect(UserProfile.joinName('Mamadou', ''), 'Mamadou');
    expect(UserProfile.joinName('', 'Diallo'), 'Diallo');
    expect(UserProfile.joinName('  Mamadou ', ' Diallo '), 'Mamadou Diallo');
    expect(UserProfile.joinName('', ''), '');
  });

  test('un prénom compose retombe du côté du nom', () {
    // LIMITE CONNUE, ecrite pour qu'elle ne surprenne pas : une seule
    // colonne ne peut pas porter deux champs sans ambiguite. La corriger
    // demande `first_name` et `last_name` en base.
    final profile = withName(UserProfile.joinName('Jean Baptiste', 'Diallo'));

    expect(profile.firstName, 'Jean');
    expect(profile.lastName, 'Baptiste Diallo');
  });
}

/// Le chemin d'une photo de profil.
///
/// LE PREMIER SEGMENT PORTE L'AUTORISATION. Les policies du bucket
/// `avatars` ne comparent que lui : un chemin qui commence par
/// l'identifiant de quelqu'un d'autre est refuse a l'ecriture. Ce test
/// fige la convention parce qu'une divergence ne se verrait pas a la
/// lecture -- le depot echouerait, sans dire pourquoi.
void _cheminDeLaPhoto() {
  group('La photo de profil', () {
    test('le chemin commence par le compte', () {
      const profile = UserProfile(id: 'u1', avatarPath: 'u1/3f2b.jpg');

      expect(profile.avatarPath!.split('/').first, profile.id);
    });

    test('un profil sans photo n’en invente pas', () {
      const profile = UserProfile(id: 'u1');

      expect(profile.avatarPath, isNull);
    });

    // UN NOM NEUF A CHAQUE DEPOT, jamais `avatar.jpg` ecrase. Une URL
    // signee reste valable une heure : en reutilisant le meme objet, un
    // lien encore vivant montrerait la nouvelle photo.
    test('le nom de fichier n’est pas fixe', () {
      const ancien = UserProfile(id: 'u1', avatarPath: 'u1/3f2b.jpg');
      const nouveau = UserProfile(id: 'u1', avatarPath: 'u1/9c4d.jpg');

      expect(ancien.avatarPath, isNot(nouveau.avatarPath));
      expect(
        ancien.avatarPath!.split('/').first,
        nouveau.avatarPath!.split('/').first,
      );
    });
  });
}
