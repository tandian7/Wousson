import 'package:flutter_test/flutter_test.dart';
import 'package:wousson/core/config/app_config.dart';

/// Ce test fait respecter une regle de `CLAUDE.md` : aucun secret serveur
/// dans le client. Il echoue si un build injecte une cle serveur par
/// `--dart-define` ou `--dart-define-from-file`.
///
/// Il tourne en CI avec exactement la meme configuration que le build livre,
/// ce qui en fait un controle reel et non une simple convention ecrite.
///
/// LE CONTROLE VA DANS LES DEUX SENS, et c'est ce qui manquait. Il ne
/// verifiait que « tout secret detecte est interdit » -- une implication
/// vraie meme si la detection ne couvrait rien. `BREVO_SMTP_KEY` figurait
/// dans les interdits sans etre lue nulle part : injectee dans un build,
/// elle partait dans le bundle et le controle restait vert.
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

  test('tout secret detecte est bien interdit', () {
    for (final key in AppConfig.leakedServerSecrets) {
      expect(AppConfig.forbiddenKeys, contains(key));
    }
  });

  test('toute cle interdite est reellement detectable', () {
    // LE SENS QUI MANQUAIT. Une cle interdite que le garde ne sait pas
    // reconnaitre est une interdiction decorative : elle rassure sans rien
    // arreter.
    for (final key in AppConfig.forbiddenKeys) {
      expect(
        AppConfig.detectableKeys,
        contains(key),
        reason:
            '$key est declaree interdite mais AppConfig ne la lit pas. '
            'Injectee par --dart-define, elle partirait dans le bundle sans '
            'que ce controle bronche. Ajouter sa constante et son entree '
            'dans _serverSecrets.',
      );
    }
  });

  test('une cle Brevo injectee dans le build est detectee', () {
    // CE TEST SE LIT DANS LES DEUX MODES, et c'est voulu : il vaut aussi
    // bien pour un build ordinaire que pour la demonstration.
    //
    //   flutter test --dart-define=BREVO_SMTP_KEY=valeur-factice
    //
    // fait passer la branche du bas, et le premier test de ce fichier
    // echoue alors -- ce qui est exactement le comportement attendu.
    //
    // Aucune vraie cle ici, et la valeur n'est jamais affichee : on ne
    // regarde que la presence du NOM dans le rapport.
    const injectee = String.fromEnvironment('BREVO_SMTP_KEY');

    if (injectee.isEmpty) {
      expect(
        AppConfig.leakedServerSecrets,
        isNot(contains('BREVO_SMTP_KEY')),
        reason: 'aucune cle n est injectee : le garde ne doit rien signaler',
      );
    } else {
      expect(
        AppConfig.leakedServerSecrets,
        contains('BREVO_SMTP_KEY'),
        reason:
            'une cle SMTP a ete injectee dans ce build et le garde ne l a '
            'pas vue : la faille H-2 est de retour',
      );
    }
  });
}
