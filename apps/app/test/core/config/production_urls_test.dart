import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:wousson/core/config/app_config.dart';

/// Ou menent les liens que le produit envoie.
///
/// POURQUOI CE TEST EXISTE. Le 5 septembre 2026, une invitation de
/// responsable portait `https://wousson-app.netlify.app/accept-invitation`.
/// L'hebergeur avait change ; l'adresse, elle, dormait dans un secret
/// d'Edge Function pose une semaine plus tot. Rien ne pouvait le dire : ni
/// la compilation, ni les tests, ni la relecture -- l'ancien domaine
/// n'apparaissait nulle part dans le depot, et repondait 404 chez son
/// destinataire.
///
/// Le lien d'invitation est la SEULE piece du produit qu'un inconnu recoit
/// avant d'avoir un compte. S'il tombe a cote, il n'a aucun moyen de
/// revenir : ni session, ni mot de passe, et l'inscription libre est
/// fermee. D'ou ces deux verifications, qui tiennent en une phrase --
/// l'application vise `app.wousson.com`, et le code ne connait aucun
/// ancien hebergeur.
void main() {
  const production = 'https://app.wousson.com';

  /// Hebergeurs que le produit a quittes. Une adresse d'essai qui traine
  /// dans une constante est un lien mort en production.
  const anciens = <String>['netlify.app', 'vercel.app', 'ngrok'];

  test('l application vise son propre domaine', () {
    expect(AppConfig.appUrl, production);
  });

  test('le lien d acceptation porte le jeton sur ce domaine', () {
    final lien = AppConfig.acceptInvitationUrl('abc123');

    expect(lien, startsWith('$production/accept-invitation'));
    expect(lien, contains('token=abc123'));
  });

  test('aucun ancien hebergeur ne subsiste dans ce qui est livre', () {
    final racine = Directory.current.path;
    final sources = <Directory>[
      Directory('$racine/lib'),
      Directory('$racine/../../supabase/functions'),
    ];

    final coupables = <String>[];
    for (final dossier in sources) {
      if (!dossier.existsSync()) continue;
      for (final entite in dossier.listSync(recursive: true)) {
        if (entite is! File) continue;
        if (!entite.path.endsWith('.dart') && !entite.path.endsWith('.ts')) {
          continue;
        }
        final contenu = entite.readAsStringSync();
        for (final ancien in anciens) {
          if (contenu.contains(ancien)) {
            coupables.add('${entite.path} : $ancien');
          }
        }
      }
    }

    expect(coupables, isEmpty, reason: coupables.join('\n'));
  });
}
