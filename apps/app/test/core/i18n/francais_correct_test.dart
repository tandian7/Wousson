import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Quatrieme contrat verifie automatiquement : l'application ecrit en
/// francais.
///
/// POURQUOI IL EXISTE. Pendant longtemps, les 1348 litteraux de `lib/` ne
/// portaient pas un seul accent. Ce n'etait pas une perte d'encodage,
/// base, connexion et colonnes sont en UTF-8, et `supabase/tests/
/// unicode-francais.test.mjs` le mesure a chaque passage. C'etait une
/// habitude d'ecriture, que rien n'arretait : « Securite », « Parametres »,
/// « l utilisateur » se relisaient sans declencher quoi que ce soit.
///
/// CE QUE CE TEST ATTRAPE : les deux fautes qui reviennent seules. Un mot
/// francais prive de son accent, et une elision privee de son apostrophe.
/// Les deux se voient chez le client, sur l'ecran ou il cherchait de
/// l'aide.
///
/// CE QU'IL NE TOUCHE PAS : les cles de base (`wireName`), les chemins de
/// route, les noms de colonne, les variables d'environnement et les
/// fragments que PostgreSQL redige en anglais. Ceux-la sont compares octet
/// pour octet a l'autre bout : un accent les casserait. La separation est
/// deja dans le code, un enum porte `wireName` ET `label`, et ce test
/// s'appuie dessus plutot que de la deviner.
void main() {
  final racine = Directory('${Directory.current.path}/lib');

  final fichiers = racine
      .listSync(recursive: true)
      .whereType<File>()
      .where((f) => f.path.endsWith('.dart'))
      // Recopie a l'identique du texte du serveur, fautes comprises : il
      // doit correspondre au caractere pres pour etre reconnu.
      .where((f) => !f.path.endsWith('server_messages.dart'))
      // Le catalogue anglais : « account’s » n'est pas une élision
      // française. Le catalogue français, lui, reste lu (ADR-022).
      .where((f) => !f.path.endsWith('app_localizations_en.dart'))
      .toList();

  test('le repertoire lib est bien celui qu’on croit', () {
    // Un test qui ne lit rien passe toujours. Celui-ci doit echouer si
    // l'arborescence bouge, pas devenir silencieusement decoratif.
    expect(fichiers.length, greaterThan(100));
  });

  test('aucun mot français ne circule sans son accent', () {
    final fautes = <String>[];

    for (final fichier in fichiers) {
      final lignes = fichier.readAsLinesSync();
      for (var i = 0; i < lignes.length; i++) {
        for (final texte in _litterauxAffiches(lignes[i])) {
          for (final entree in _sansAccent.entries) {
            // `\b` de Dart ignore les lettres accentuees : « Paramètres »
            // offrirait alors une frontiere avant « tres ». La classe
            // explicite est la seule qui tienne en francais.
            if (RegExp(
              '(?<![A-Za-zÀ-ÿ])${entree.key}(?![A-Za-zÀ-ÿ])',
              caseSensitive: false,
            ).hasMatch(texte)) {
              fautes.add(
                '${_court(fichier.path)}:${i + 1}  '
                '« ${entree.key} » devrait s’écrire « ${entree.value} » '
                'dans : $texte',
              );
            }
          }
        }
      }
    }

    expect(fautes, isEmpty, reason: fautes.join('\n'));
  });

  test('aucune apostrophe droite ne circule dans un texte affiché', () {
    // `'` est la touche du clavier, `’` celle du francais. Laisser les deux
    // circuler met deux libelles voisins en desaccord, « Centre d'aide »
    // sous « Guide d’utilisation », et une recherche sur l'un ne trouve
    // pas l'autre.
    final fautes = <String>[];
    final droite = RegExp(r"[A-Za-zÀ-ÿ]'[A-Za-zÀ-ÿ]");

    for (final fichier in fichiers) {
      final lignes = fichier.readAsLinesSync();
      for (var i = 0; i < lignes.length; i++) {
        for (final texte in _litterauxAffiches(lignes[i])) {
          if (!droite.hasMatch(texte)) continue;
          fautes.add(
            '${_court(fichier.path)}:${i + 1}  '
            'apostrophe droite au lieu de « ’ » dans : $texte',
          );
        }
      }
    }

    expect(fautes, isEmpty, reason: fautes.join('\n'));
  });

  test('le site public n’écrit qu’une apostrophe', () {
    // LE SITE N'A PAS DE LANCEUR DE TESTS, seulement ESLint. Ce contrat vit
    // donc ici, comme celui de `public_site_parity_test.dart` qui lit deja
    // `apps/web` depuis Flutter : un menu de l'application et la page
    // qu'il ouvre doivent s'ecrire pareil.
    //
    // Une apostrophe droite entre deux lettres ne peut pas etre un
    // delimiteur TypeScript. Echappee (`l\'adresse`) ou non, elle est du
    // texte, et c'est la mauvaise.
    final site = Directory('${Directory.current.path}/../web/src');
    expect(site.existsSync(), isTrue, reason: 'apps/web/src introuvable');

    final droite = RegExp(r"[A-Za-zÀ-ÿ]\\?'[A-Za-zÀ-ÿ]");
    final fautes = <String>[];

    for (final fichier
        in site
            .listSync(recursive: true)
            .whereType<File>()
            .where((f) => f.path.endsWith('.ts') || f.path.endsWith('.tsx'))) {
      final lignes = fichier.readAsLinesSync();
      for (var i = 0; i < lignes.length; i++) {
        final trouve = droite.firstMatch(lignes[i]);
        if (trouve == null) continue;
        fautes.add(
          '${fichier.path.replaceAll('\\', '/').split('/web/').last}:${i + 1}'
          '  « ${trouve.group(0)} »',
        );
      }
    }

    expect(fautes, isEmpty, reason: fautes.join('\n'));
  });

  test('aucune élision ne perd son apostrophe', () {
    final fautes = <String>[];

    // « l utilisateur », « d une », « qu il » : une lettre d'elision,
    // une espace, puis une voyelle. En francais, cette suite n'existe pas
    // autrement que par une apostrophe manquante.
    final elision = RegExp(
      r'(?<![A-Za-zÀ-ÿ])(l|d|n|j|c|s|m|t|qu|jusqu|lorsqu|aujourd)'
      r' (?=[aeiouyhàâäéèêëîïôöùûü])',
      caseSensitive: false,
    );

    for (final fichier in fichiers) {
      final lignes = fichier.readAsLinesSync();
      for (var i = 0; i < lignes.length; i++) {
        for (final texte in _litterauxAffiches(lignes[i])) {
          final trouve = elision.firstMatch(texte);
          if (trouve == null) continue;
          fautes.add(
            '${_court(fichier.path)}:${i + 1}  '
            'apostrophe manquante après « ${trouve.group(1)} » '
            'dans : $texte',
          );
        }
      }
    }

    expect(fautes, isEmpty, reason: fautes.join('\n'));
  });

  test('aucun symbole décoratif ne remplace un mot', () {
    // Une flèche pour « ouvrir », un tiret pour « aucune valeur », un point
    // médian pour « et » : le lecteur doit deviner ce que le symbole veut
    // dire. Le mot le dit. Les guillemets « » restent, ils sont du
    // français.
    final decoratif = RegExp('[→←↑↓—–•·✓✔✕✗⚡✨🚀]');
    final fautes = <String>[];

    void lire(File fichier, String nom, {required bool toutLeTexte}) {
      final lignes = fichier.readAsLinesSync();
      for (var i = 0; i < lignes.length; i++) {
        final nu = lignes[i].trimLeft();
        if (nu.startsWith('//') || nu.startsWith('*') || nu.startsWith('/*')) {
          continue;
        }
        // Dans Dart, seul le texte entre guillemets s'affiche. Dans le
        // site, le texte JSX n'a pas de guillemets : toute la ligne compte.
        final textes = toutLeTexte
            ? <String>[lignes[i]]
            : RegExp(
                "'([^'\\n]*)'|\"([^\"\\n]*)\"",
              ).allMatches(lignes[i]).map((m) => m.group(0)!);
        for (final texte in textes) {
          final trouve = decoratif.firstMatch(texte);
          if (trouve == null) continue;
          fautes.add('$nom:${i + 1}  « ${trouve.group(0)} » dans : $texte');
        }
      }
    }

    for (final fichier in fichiers) {
      lire(fichier, _court(fichier.path), toutLeTexte: false);
    }

    final site = Directory('${Directory.current.path}/../web/src');
    for (final fichier
        in site
            .listSync(recursive: true)
            .whereType<File>()
            .where((f) => f.path.endsWith('.ts') || f.path.endsWith('.tsx'))) {
      lire(
        fichier,
        fichier.path.replaceAll('\\', '/').split('/web/').last,
        toutLeTexte: true,
      );
    }

    expect(fautes, isEmpty, reason: fautes.join('\n'));
  });
}

String _court(String chemin) =>
    chemin.replaceAll('\\', '/').split('/lib/').last;

/// Les litteraux d'une ligne, une fois ecartes ceux que l'utilisateur ne
/// lit pas.
Iterable<String> _litterauxAffiches(String ligne) sync* {
  final nu = ligne.trimLeft();
  if (nu.startsWith('//') || nu.startsWith('*') || nu.startsWith('/*')) return;
  if (nu.startsWith('import ') || nu.startsWith('export ')) return;

  for (final trouve in RegExp(
    "'([^'\\n]*)'|\"([^\"\\n]*)\"",
  ).allMatches(ligne)) {
    final texte = trouve.group(1) ?? trouve.group(2) ?? '';
    // Une interpolation qui porte elle-meme une apostrophe
    // (`${x == null ? '' : y}`) decoupe la ligne aux mauvais endroits. Le
    // garde s'abstient plutot que de crier sur un decoupage faux.
    if (RegExp(r'\$\{[^}]*$').hasMatch(texte)) return;
    if (_technique(texte)) continue;
    // `${detail == null ? ...}` est du CODE dans une chaine. Le nom d'une
    // variable n'a pas a porter d'accent ; le lire comme du texte ferait
    // crier le garde sur une faute qui n'existe pas.
    yield texte.replaceAll(
      RegExp(r'\$\{[^{}]*\}|\$[A-Za-z_][A-Za-z0-9_]*'),
      ' ',
    );
  }
}

/// Reprend, terme pour terme, les exclusions de `tools/french/accentuate.mjs`.
bool _technique(String s) {
  if (s.length < 2) return true;
  if (RegExp(r'^[a-z0-9_]+$').hasMatch(s)) return true; // cle, wireName
  if (RegExp(r'^[A-Z0-9]+(_[A-Z0-9]+)+$').hasMatch(s)) return true; // env
  if (RegExp(r'^[a-z0-9_\-/.:]+$').hasMatch(s)) return true; // chemin, slug
  if (s.startsWith('http') || s.startsWith('/')) return true;
  if (RegExp(r'^[a-z0-9_]+(\s*,\s*[a-z0-9_()!:.*]*)+\s*$').hasMatch(s)) {
    return true; // liste de colonnes
  }
  if (RegExp(r'\.(ts|dart|mjs|json|md|html|css|sql)\b').hasMatch(s) &&
      s.contains('/')) {
    return true;
  }
  if (!RegExp('[A-Za-z]').hasMatch(s)) return true;
  return _anglais.contains(s);
}

/// Fragments compares a ce que renvoie un serveur : ils restent en anglais.
const Set<String> _anglais = <String>{
  'SocketException',
  'ClientException',
  'HandshakeException',
  'TimeoutException',
  'Failed host lookup',
  'permission denied',
  'must be owner',
  'does not exist',
  'already exists',
  'invalid input syntax',
  'value too long',
  'out of range',
  'division by zero',
  'could not',
  'no rows',
  'json object requested',
  'stack depth',
  'canceling statement',
  'deadlock detected',
  'too large',
  '7 days',
  '14 days',
};

/// Le vocabulaire du produit, dans sa forme fautive.
///
/// Volontairement court : il couvre les mots que le produit ecrit tous les
/// jours, pas le dictionnaire. Un mot qui manque ici ne casse rien ; un mot
/// de trop rendrait le garde bavard, et un garde bavard finit desactive.
const Map<String, String> _sansAccent = <String, String>{
  'acces': 'accès',
  'alveole': 'alvéole',
  'alveoles': 'alvéoles',
  'apres': 'après',
  'categorie': 'catégorie',
  'cloture': 'clôture',
  'cout': 'coût',
  'creance': 'créance',
  'creances': 'créances',
  'cree': 'créé',
  'creer': 'créer',
  'deja': 'déjà',
  'depense': 'dépense',
  'depenses': 'dépenses',
  'detail': 'détail',
  'donnee': 'donnée',
  'donnees': 'données',
  'duree': 'durée',
  'echec': 'échec',
  'ecran': 'écran',
  'element': 'élément',
  'etat': 'état',
  'ete': 'été',
  'etre': 'être',
  'evenement': 'événement',
  'identite': 'identité',
  'mortalite': 'mortalité',
  'mortalites': 'mortalités',
  'numero': 'numéro',
  'oeuf': 'œuf',
  'oeufs': 'œufs',
  'parametres': 'paramètres',
  'periode': 'période',
  'quantite': 'quantité',
  'reessayez': 'réessayez',
  'reforme': 'réforme',
  'reglement': 'règlement',
  'reseau': 'réseau',
  'securite': 'sécurité',
  'telephone': 'téléphone',
  'tres': 'très',
  'unite': 'unité',
  'verifiez': 'vérifiez',
  'zero': 'zéro',
  // Les mots que la premiere passe avait oublies. Ils sont ici parce qu'ils
  // sont revenus : « Confidentialite » et « Conditions generales » dans le
  // menu, « Coordonnees » dans le profil, « Vente soldee » dans les
  // creances. Un dictionnaire ne se devine pas, il se complete.
  'confidentialite': 'confidentialité',
  'coordonnees': 'coordonnées',
  'definitive': 'définitive',
  'designation': 'désignation',
  'desormais': 'désormais',
  'evolution': 'évolution',
  'generales': 'générales',
  'journee': 'journée',
  'journees': 'journées',
  'materiel': 'matériel',
  'present': 'présent',
  'renseigne': 'renseigné',
  'renseignee': 'renseignée',
  'resilie': 'résilié',
  'soldee': 'soldée',
  'verification': 'vérification',
};
