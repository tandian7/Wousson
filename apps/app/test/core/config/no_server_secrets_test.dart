import 'package:flutter_test/flutter_test.dart';
import 'package:wousson/core/config/app_config.dart';

/// Ce test fait respecter une regle de `CLAUDE.md` : aucun secret serveur
/// dans le client. Il echoue si un build injecte une cle serveur par
/// `--dart-define` ou `--dart-define-from-file`.
///
/// Il tourne en CI avec exactement la meme configuration que le build livre,
/// ce qui en fait un controle reel et non une simple convention ecrite.
void main() {
  test('aucun secret serveur n est injecte dans le client', () {
    expect(
      AppConfig.leakedServerSecrets,
      isEmpty,
      reason:
          'Des secrets serveur sont presents dans la configuration de ce build. '
          'Ils finiraient dans le binaire livre, donc lisibles par un tiers. '
          'Retirer ces cles du fichier .env de l application et les revoquer, '
          'car elles sont a considerer comme compromises. '
          'Leur place est dans supabase/functions/.env uniquement.',
    );
  });

  test('la liste des cles interdites couvre tous les secrets detectes', () {
    for (final key in AppConfig.leakedServerSecrets) {
      expect(AppConfig.forbiddenKeys, contains(key));
    }
  });
}
