import 'package:flutter_test/flutter_test.dart';
import 'package:wousson/core/config/app_config.dart';

void main() {
  group('AppConfig', () {
    // `APP_ENV` est lu a la compilation : ce test visait le defaut du code
    // et mesurait la configuration du build. Il echouait donc en CI, qui
    // passe la configuration livree -- APP_ENV=production -- et il n avait
    // jamais ete vert depuis le premier commit.
    test('un environnement non renseigne donne local', () {
      expect(AppEnvironment.fromName(''), AppEnvironment.local);
    });

    test('un nom d’environnement inconnu retombe sur local', () {
      expect(AppEnvironment.fromName('n-importe-quoi'), AppEnvironment.local);
    });

    test(
      'signale les clés manquantes quand le backend n’est pas configure',
      () {
        if (AppConfig.hasBackendConfig) {
          expect(AppConfig.missingKeys, isEmpty);
        } else {
          expect(AppConfig.missingKeys, isNotEmpty);
        }
      },
    );
  });
}
