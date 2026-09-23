import 'package:flutter_test/flutter_test.dart';
import 'package:wousson/core/auth/signup_link.dart';

/// Le lien de confirmation d'inscription (ADR-023).
void main() {
  test('le lien complet porte son jeton', () {
    expect(
      signupTokenIn(Uri.parse('/confirm-signup?token_hash=abc&type=signup')),
      'abc',
    );
  });

  test('un jeton d’un autre type ne passe pas pour une inscription', () {
    expect(
      signupTokenIn(Uri.parse('/confirm-signup?token_hash=abc&type=recovery')),
      isNull,
    );
    expect(signupTokenIn(Uri.parse('/confirm-signup?token_hash=abc')), isNull);
  });

  test('un jeton vide ne vaut rien', () {
    expect(
      signupTokenIn(Uri.parse('/confirm-signup?token_hash=%20&type=signup')),
      isNull,
    );
  });
}
