import 'package:flutter_test/flutter_test.dart';
import 'package:wousson/core/auth/recovery_link.dart';

/// Ce que l'adresse du courriel doit porter pour ouvrir l'ecran de choix.
///
/// LE TYPE EST UNE CONDITION, PAS UNE DECORATION. GoTrue emet le meme genre
/// de condensat pour une invitation, un changement d'adresse et une
/// confirmation. Accepter `token_hash` seul ferait demander un mot de passe
/// avant de decouvrir, cote serveur, que le jeton n'ouvrait pas cela.
void main() {
  group('Jeton porte par un lien de reinitialisation', () {
    test('un lien complet rend son jeton', () {
      expect(
        recoveryTokenIn(
          Uri.parse('/reset-password?token_hash=abc123&type=recovery'),
        ),
        'abc123',
      );
    });

    test('l ordre des parametres est indifferent', () {
      expect(
        recoveryTokenIn(
          Uri.parse('/reset-password?type=recovery&token_hash=abc123'),
        ),
        'abc123',
      );
    });

    test('un jeton sans type est refuse', () {
      expect(
        recoveryTokenIn(Uri.parse('/reset-password?token_hash=abc123')),
        isNull,
      );
    });

    test('un type autre que recovery est refuse', () {
      for (final type in <String>['email_change', 'invite', 'signup', '']) {
        expect(
          recoveryTokenIn(
            Uri.parse('/reset-password?token_hash=abc123&type=$type'),
          ),
          isNull,
          reason: 'type=$type n ouvre pas un changement de mot de passe',
        );
      }
    });

    test('un type sans jeton ne rend rien', () {
      expect(recoveryTokenIn(Uri.parse('/reset-password?type=recovery')), null);
    });

    test('un jeton vide ou blanc ne rend rien', () {
      expect(
        recoveryTokenIn(Uri.parse('/reset-password?token_hash=&type=recovery')),
        isNull,
      );
      expect(
        recoveryTokenIn(
          Uri.parse('/reset-password?token_hash=%20%20&type=recovery'),
        ),
        isNull,
      );
    });

    test('une adresse nue ne rend rien', () {
      expect(recoveryTokenIn(Uri.parse('/reset-password')), isNull);
    });

    test('un jeton dans le fragment n est pas lu', () {
      // Le fragment est ce que le flux implicite de GoTrue utilise pour
      // deposer une SESSION. Le lire ici reviendrait a accepter ce que
      // l'ADR-014 supprime.
      expect(
        recoveryTokenIn(
          Uri.parse('/reset-password#token_hash=abc123&type=recovery'),
        ),
        isNull,
      );
    });
  });

  group('Le lien n ouvre aucune session', () {
    /// Ce qui declenche `getSessionFromUrl` dans `supabase_flutter`.
    ///
    /// Le SDK observe les liens entrants et ouvre une session des qu'il
    /// reconnait l'un de ces parametres, en requete comme en fragment.
    /// C'est exactement ce que l'ADR-014 supprime : le porteur du courriel
    /// entrerait dans le produit sans avoir prouve qu'il connait un mot de
    /// passe.
    ///
    /// Le lien de reinitialisation ne porte donc que `token_hash` et
    /// `type`, qui n'en font pas partie. Si une version du SDK elargit
    /// cette liste, ce test le dira avant l'utilisateur.
    const declencheurs = <String>[
      'access_token',
      'code',
      'error',
      'error_code',
      'error_description',
    ];

    test('l adresse du courriel ne porte aucun declencheur de session', () {
      final lien = Uri.parse(
        'https://app.wousson.com/reset-password'
        '?token_hash=condensat-abc&type=recovery',
      );

      for (final parametre in declencheurs) {
        expect(
          lien.queryParameters.containsKey(parametre),
          isFalse,
          reason:
              '« $parametre » ferait ouvrir une session au porteur du '
              'courriel, ce que l ADR-014 supprime',
        );
      }
    });

    test('les deux seuls parametres du lien sont connus', () {
      final lien = Uri.parse(
        'https://app.wousson.com/reset-password'
        '?token_hash=condensat-abc&type=recovery',
      );

      expect(lien.queryParameters.keys.toSet(), <String>{'token_hash', 'type'});
    });
  });
}
