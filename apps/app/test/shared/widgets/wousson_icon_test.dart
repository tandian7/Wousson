import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:wousson/app/shell/navigation_groups.dart';
import 'package:wousson/app/shell/navigation_layout.dart';
import 'package:wousson/features/notifications/domain/app_notification.dart';
import 'package:wousson/shared/widgets/wousson_icon.dart';

/// Les icones metier : un fichier par fonction, la meme icone partout.
void main() {
  test('chaque icône métier a son fichier SVG', () {
    for (final glyph in WoussonGlyph.values) {
      expect(File(glyph.asset).existsSync(), isTrue, reason: glyph.asset);
    }
  });

  test('les détails blancs sont séparés de la forme', () {
    for (final glyph in WoussonGlyph.values) {
      final (shape, details) = splitGlyph(File(glyph.asset).readAsStringSync());

      expect(shape, startsWith('<svg'), reason: glyph.id);
      expect(
        shape.toLowerCase(),
        isNot(contains('#fff')),
        reason: '${glyph.id} : un détail blanc resterait peint sur la forme',
      );
      expect(details?.toLowerCase() ?? '', isNot(contains('#fff')));
    }
  });

  test('une icône sans détail n’a rien à évider', () {
    final (_, details) = splitGlyph(
      File(WoussonGlyph.ponte.asset).readAsStringSync(),
    );
    expect(details, isNull);
  });

  test('une même fonction porte la même icône partout', () {
    final tabs = <AppTab>[
      for (final group in NavigationGroups.all) ...group.entries,
      for (final tabs in NavigationLayouts.byRole.values) ...tabs,
    ];

    WoussonGlyph? glyphOf(String path) => tabs
        .where((t) => t.path == path && t.glyph != null)
        .map((t) => t.glyph)
        .toSet()
        .single;

    expect(glyphOf('/livestock'), WoussonGlyph.effectif);
    expect(glyphOf('/production'), WoussonGlyph.ponte);
    expect(glyphOf('/inventory'), WoussonGlyph.stocks);
    expect(glyphOf('/home'), WoussonGlyph.accueil);
    expect(glyphOf('/farms'), WoussonGlyph.fermes);

    // L'alerte de stock porte le sac d'aliment du menu Stocks.
    expect(NotificationKind.inventoryLow.glyph, WoussonGlyph.stocks);
  });
}
