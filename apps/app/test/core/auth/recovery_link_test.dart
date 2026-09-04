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
}
