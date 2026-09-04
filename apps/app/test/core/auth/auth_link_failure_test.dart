import 'package:flutter_test/flutter_test.dart';
import 'package:wousson/core/auth/auth_link_failure.dart';

void main() {
  group('Lecture du code', () {
    test('parametres de requete', () {
      final uri = Uri.parse(
        '/?error=access_denied&error_code=otp_expired'
        '&error_description=Email+link+is+invalid+or+has+expired',
      );
      expect(authLinkFailure(uri), 'otp_expired');
    });

    test('fragment, comme le renvoie le flux implicite', () {
      final uri = Uri.parse('/#error=access_denied&error_code=otp_expired');
      expect(authLinkFailure(uri), 'otp_expired');
    });

    test('a defaut de code precis, le motif general suffit', () {
      final uri = Uri.parse('/?error=access_denied');
      expect(authLinkFailure(uri), 'access_denied');
    });

    test('une adresse ordinaire ne porte aucun echec', () {
      expect(authLinkFailure(Uri.parse('/reset-password?code=abc')), isNull);
      expect(authLinkFailure(Uri.parse('/collection')), isNull);
    });

    test('un fragment qui n est pas une liste de parametres', () {
      expect(authLinkFailure(Uri.parse('/#/collection')), isNull);
    });
  });

  group('Message', () {
    test('un lien expire dit qu il faut en demander un autre', () {
      expect(
        authLinkFailureMessage('otp_expired'),
        contains('Demandez-en un nouveau'),
      );
    });

    test('un code inconnu reste comprehensible', () {
      final message = authLinkFailureMessage('quelque_chose_de_nouveau');
      expect(message, contains('Demandez-en un nouveau'));
      expect(message, isNot(contains('quelque_chose_de_nouveau')));
    });
  });
}
