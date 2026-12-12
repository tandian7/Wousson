import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wousson/core/errors/server_messages.dart';
import 'package:wousson/core/i18n/l10n.dart';

/// Les messages du serveur ont leur traduction (ADR-022).
///
/// POURQUOI LIRE LES MIGRATIONS. Un refus ajouté dans une fonction
/// PostgreSQL s'afficherait en français à un lecteur anglophone sans que rien
/// ne le signale, ou pire, en anglais générique sans que personne ne sache
/// qu'une phrase utile a été perdue. Ce test les extrait là où elles sont
/// écrites.
void main() {
  final fr = lookupAppLocalizations(const Locale('fr'));
  final en = lookupAppLocalizations(const Locale('en'));
  final known = <String>{for (final m in serverMessages) m.fr};

  test('chaque refus d’une fonction en service a sa traduction', () {
    final raised = _activeRaises(
      '${Directory.current.path}/../../supabase/migrations',
    );
    // Un test qui ne lit rien passe toujours.
    expect(raised.length, greaterThan(40));

    final missing = raised.where((m) => !known.contains(m)).toList()..sort();
    expect(missing, isEmpty, reason: missing.join('\n'));
  });

  test('chaque texte renvoyé par une Edge Function a sa traduction', () {
    final returned = _edgeMessages(
      '${Directory.current.path}/../../supabase/functions',
    );
    expect(returned.length, greaterThan(10));

    // Une chaîne qui finit sur une espace se poursuit par une partie
    // calculée (`${missing.join(', ')}`) : le catalogue la porte avec `%`.
    bool covered(String m) =>
        m.endsWith(' ') ? known.any((k) => k.startsWith(m)) : known.contains(m);
    final missing = returned.where((m) => !covered(m)).toList()..sort();
    expect(missing, isEmpty, reason: missing.join('\n'));
  });

  test('une traduction garde les valeurs du serveur, dans le même nombre', () {
    final ecarts = <String>[
      for (final m in serverMessages)
        if ('%'.allMatches(m.fr).length != '%'.allMatches(m.en).length) m.fr,
    ];
    expect(ecarts, isEmpty, reason: ecarts.join('\n'));
  });

  test('en français, le message passe tel quel', () {
    const message =
        'dernier responsable actif : nommez-en un autre avant de le retirer';
    expect(translateServerMessage(message, fr), message);
    expect(translateServerMessage('phrase inconnue', fr), 'phrase inconnue');
  });

  test('en anglais, le message est traduit et ses valeurs reportées', () {
    expect(
      translateServerMessage(
        'Ce règlement porterait le total encaissé à 1500000 pour une vente de 1400000',
        en,
      ),
      'This payment would bring the total collected to 1500000 for a sale of 1400000',
    );
    expect(
      translateServerMessage('Stock bas : Aliment ponte', en),
      'Low stock: Aliment ponte',
    );
  });

  test('un message inconnu ne passe jamais en français', () {
    expect(
      translateServerMessage('une phrase que personne n’a traduite', en),
      en.errorServerGeneric,
    );
  });
}

/// Les messages que lèvent les fonctions PostgreSQL EN SERVICE.
///
/// Seule compte la dernière définition de chaque fonction : une migration
/// qui la remplace remplace aussi ses messages. Une fonction supprimée ne
/// lève plus rien.
Set<String> _activeRaises(String dir) {
  final files =
      Directory(dir)
          .listSync()
          .whereType<File>()
          .where((f) => f.path.endsWith('.sql'))
          .toList()
        ..sort((a, b) => a.path.compareTo(b.path));

  final latest = <String, String>{};
  final head = RegExp(
    r'create\s+(?:or\s+replace\s+)?function\s+([\w."]+)\s*\(',
    caseSensitive: false,
  );
  final tag = RegExp(r'\bas\s+(\$\w*\$)', caseSensitive: false);
  final drop = RegExp(
    r'drop\s+function\s+(?:if\s+exists\s+)?([\w."]+)',
    caseSensitive: false,
  );

  // DANS L'ORDRE DU FICHIER. Traiter toutes les creations puis toutes les
  // suppressions effacait une fonction supprimee sous son ancienne
  // signature puis recreee juste apres : `record_farm_transfer` a ainsi
  // echappe au controle, avec cinq refus jamais traduits.
  for (final file in files) {
    final sql = file.readAsStringSync();
    final events = <(int, Match, bool)>[
      for (final m in head.allMatches(sql)) (m.start, m, true),
      for (final d in drop.allMatches(sql)) (d.start, d, false),
    ]..sort((a, b) => a.$1.compareTo(b.$1));

    for (final (_, m, isCreate) in events) {
      final name = m.group(1)!.replaceAll('"', '').toLowerCase();
      if (!isCreate) {
        latest.remove(name);
        continue;
      }
      final after = sql.substring(m.start);
      final t = tag.firstMatch(after);
      if (t == null) continue;
      final end = after.indexOf(t.group(1)!, t.end);
      if (end < 0) continue;
      latest[name] = after.substring(t.end, end);
    }
  }

  // Des chaînes adjacentes, séparées par un saut de ligne : SQL les recolle.
  final raise = RegExp(
    r"raise\s+exception\s+((?:'(?:[^']|'')*'\s*)+)",
    caseSensitive: false,
  );
  final literal = RegExp(r"'((?:[^']|'')*)'");
  return <String>{
    for (final body in latest.values)
      for (final r in raise.allMatches(body))
        literal
            .allMatches(r.group(1)!)
            .map((p) => p.group(1)!)
            .join()
            .replaceAll("''", "'"),
  };
}

/// Les textes que les Edge Functions renvoient à l'application.
///
/// Les webhooks ne parlent qu'aux fournisseurs de paiement : aucun de leurs
/// textes n'atteint un écran.
Set<String> _edgeMessages(String dir) {
  final files = Directory(dir)
      .listSync(recursive: true)
      .whereType<File>()
      .where(
        (f) =>
            f.path.endsWith('.ts') &&
            !f.path.contains('test') &&
            !f.path.replaceAll(r'\', '/').contains('/payments/'),
      );

  final call = RegExp(
    r"(?:fail\(\s*Code\.\w+,|error:)\s*((?:'(?:[^'\\]|\\.)*'\s*\+?\s*)+)[,}\n]",
  );
  final literal = RegExp(r"'((?:[^'\\]|\\.)*)'");
  return <String>{
    for (final file in files)
      for (final m in call.allMatches(file.readAsStringSync()))
        literal.allMatches(m.group(1)!).map((p) => p.group(1)!).join(),
  };
}
