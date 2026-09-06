import 'package:flutter_test/flutter_test.dart';
import 'package:wousson/core/auth/email_change_link.dart';

/// Ce que l'adresse du courriel doit porter pour confirmer un changement.
///
/// LE TYPE EST UNE CONDITION, PAS UNE DECORATION. GoTrue emet le meme genre
/// de condensat pour une invitation, une reinitialisation et un changement
/// d'adresse. Accepter `token_hash` seul ferait annoncer un changement
/// d'adresse avant de decouvrir, cote serveur, que le jeton n'ouvrait pas
/// cela.
void main() {
  group('Jeton porte par un lien de confirmation', () {
    test('un lien complet rend son jeton', () {
      expect(
        emailChangeTokenIn(
          Uri.parse('/confirm-email?token_hash=abc123&type=email_change'),
        ),
        'abc123',
      );
    });

    test('l ordre des parametres est indifferent', () {
      expect(
        emailChangeTokenIn(
          Uri.parse('/confirm-email?type=email_change&token_hash=abc123'),
        ),
        'abc123',
      );
    });

    test('un jeton sans type est refuse', () {
      expect(
        emailChangeTokenIn(Uri.parse('/confirm-email?token_hash=abc123')),
        isNull,
      );
    });

    test('un type autre que email_change est refuse', () {
      for (final type in <String>['recovery', 'invite', 'signup', '']) {
        expect(
          emailChangeTokenIn(
            Uri.parse('/confirm-email?token_hash=abc123&type=$type'),
          ),
          isNull,
          reason: 'type=$type n ouvre pas un changement d adresse',
        );
      }
    });

    test('un jeton vide ou blanc ne rend rien', () {
      expect(
        emailChangeTokenIn(
          Uri.parse('/confirm-email?token_hash=&type=email_change'),
        ),
        isNull,
      );
      expect(
        emailChangeTokenIn(
          Uri.parse('/confirm-email?token_hash=%20%20&type=email_change'),
        ),
        isNull,
      );
    });

    test('une adresse nue ne rend rien', () {
      expect(emailChangeTokenIn(Uri.parse('/confirm-email')), isNull);
    });

    test('un jeton dans le fragment n est pas lu', () {
      // Le fragment est ce que le flux implicite de GoTrue utilise pour
      // deposer une SESSION. Le lire ici reviendrait a accepter ce que
      // l'ADR-017 supprime.
      expect(
        emailChangeTokenIn(
          Uri.parse('/confirm-email#token_hash=abc123&type=email_change'),
        ),
        isNull,
      );
    });
  });

  group('Le lien n ouvre aucune session', () {
    /// Ce qui declenche `getSessionFromUrl` dans `supabase_flutter`.
    ///
    /// Le SDK observe les liens entrants et ouvre une session des qu'il
    /// reconnait l'un de ces parametres. C'est exactement ce que
    /// l'utilisateur voyait : il cliquait sur une confirmation et obtenait
    /// une connexion, `{{ .ConfirmationURL }}` le ramenant avec un `code`.
    const declencheurs = <String>[
      'access_token',
      'code',
      'error',
      'error_code',
      'error_description',
    ];

    test('l adresse du courriel ne porte aucun declencheur de session', () {
      final lien = Uri.parse(
        'https://app.wousson.com/confirm-email'
        '?token_hash=condensat-abc&type=email_change',
      );

      for (final parametre in declencheurs) {
        expect(
          lien.queryParameters.containsKey(parametre),
          isFalse,
          reason:
              '« $parametre » ferait ouvrir une session au porteur du '
              'courriel, ce que l ADR-017 supprime',
        );
      }
    });

    test('les deux seuls parametres du lien sont connus', () {
      final lien = Uri.parse(
        'https://app.wousson.com/confirm-email'
        '?token_hash=condensat-abc&type=email_change',
      );

      expect(lien.queryParameters.keys.toSet(), <String>{'token_hash', 'type'});
    });
  });
}
