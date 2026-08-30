import 'package:flutter_test/flutter_test.dart';
import 'package:wousson/core/config/app_config.dart';

void main() {
  group('AppConfig', () {
    test('l environnement par defaut est local', () {
      expect(AppConfig.environment, AppEnvironment.local);
    });

    test('un nom d environnement inconnu retombe sur local', () {
      expect(AppEnvironment.fromName('n-importe-quoi'), AppEnvironment.local);
    });

    test(
      'signale les cles manquantes quand le backend n est pas configure',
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
