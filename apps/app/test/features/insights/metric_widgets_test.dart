import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wousson/app/theme/wousson_theme.dart';
import 'package:wousson/features/insights/presentation/metric_widgets.dart';
import 'package:wousson/l10n/generated/app_localizations.dart';

/// Un chiffre ne doit jamais deborder de sa tuile.
///
/// UNE TUILE FAIT LA MOITIE D'UN TELEPHONE. `MetricGrid` pose deux colonnes
/// sous 640 px, soit environ 160 px par tuile sur un ecran de 360. Un
/// montant en francs guineens y depasse vite : « 4 200 000 GNF » debordait
/// par la droite, et le debordement ne se voit qu'a l'ecran, jamais dans
/// un diff.
void main() {
  Future<void> pumpTile(
    WidgetTester tester,
    Widget tile, {
    double width = 160,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('fr'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: WoussonTheme.light,
        home: Scaffold(
          body: Center(
            child: SizedBox(width: width, child: tile),
          ),
        ),
      ),
    );
  }

  testWidgets('un montant long rétrécit au lieu de déborder', (tester) async {
    await pumpTile(
      tester,
      const MetricTile(label: 'Coût par alvéole', value: '4 200 000 GNF'),
    );

    expect(
      tester.takeException(),
      isNull,
      reason: 'un débordement ne se voit qu’à l’écran, jamais dans un diff',
    );
    expect(find.text('4 200 000 GNF'), findsOneWidget);
  });

  testWidgets('le montant reste entier, il n’est pas tronqué', (tester) async {
    // ELLIPSE INTERDITE SUR UN MONTANT. « 4 200 0… » est pire que rien : on
    // croit lire un chiffre et on en lit un autre.
    await pumpTile(
      tester,
      const MetricTile(label: 'Dépenses', value: '12 345 678 GNF'),
      width: 90,
    );

    expect(tester.takeException(), isNull);

    final rendered = tester.widget<Text>(find.text('12 345 678 GNF'));
    expect(rendered.overflow, isNot(TextOverflow.ellipsis));
  });

  testWidgets('une valeur avec unité ne déborde pas non plus', (tester) async {
    await pumpTile(
      tester,
      const MetricTile(label: 'Taux de ponte', value: '87,2', unit: '%'),
      width: 120,
    );

    expect(tester.takeException(), isNull);
    expect(find.text('%'), findsOneWidget);
  });

  testWidgets(
    'une donnée absente se dit en toutes lettres, jamais par un zéro',
    (tester) async {
      // Une donnee absente et une valeur nulle appellent des reactions
      // opposees : commander de l'aliment, ou comprendre pourquoi la ferme
      // ne produit plus.
      await pumpTile(tester, const MetricTile(label: 'Coût', value: null));

      expect(find.text('Non calculé'), findsOneWidget);
      expect(find.text('0'), findsNothing);
    },
  );

  testWidgets('une grille étroite tient sur deux colonnes', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('fr'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: WoussonTheme.light,
        home: const Scaffold(
          body: SizedBox(
            width: 360,
            child: MetricGrid(
              tiles: <Widget>[
                MetricTile(label: 'Coût par alvéole', value: '4 200 000 GNF'),
                MetricTile(label: 'Alvéoles produites', value: '61'),
              ],
            ),
          ),
        ),
      ),
    );

    expect(tester.takeException(), isNull);
  });

  testWidgets('trente barres portent six libellés au plus, sans débordement', (
    tester,
  ) async {
    await pumpTile(
      tester,
      PeriodBars(
        values: List<double>.generate(30, (i) => i.toDouble()),
        labels: List<String>.generate(30, (i) => 'j${i + 1}'),
      ),
      width: 312,
    );

    expect(find.textContaining('j').evaluate().length, inInclusiveRange(2, 6));
    expect(find.text('j1'), findsOneWidget);
    expect(find.text('j2'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('douze barres gardent tous leurs libellés quand ils tiennent', (
    tester,
  ) async {
    await pumpTile(
      tester,
      PeriodBars(
        values: List<double>.filled(12, 1),
        labels: List<String>.generate(12, (i) => 'm${i + 1}'),
      ),
      width: 700,
    );
    expect(find.textContaining('m'), findsNWidgets(12));
  });

  // Recette du 12 décembre : vue mois de Ponte à 419 px, les dates sous
  // l'axe se chevauchaient.
  testWidgets('trente et un jours : aucun libellé n’en chevauche un autre', (
    tester,
  ) async {
    for (final width in <double>[280, 339, 371, 560]) {
      await pumpTile(
        tester,
        PeriodBars(
          values: List<double>.filled(31, 1),
          labels: List<String>.generate(
            31,
            (i) => '${(i + 1).toString().padLeft(2, '0')}/12',
          ),
        ),
        width: width,
      );

      final labels = find.textContaining('/12');
      final rects = <Rect>[
        for (var i = 0; i < labels.evaluate().length; i++)
          tester.getRect(labels.at(i)),
      ]..sort((a, b) => a.left.compareTo(b.left));
      expect(rects.length, greaterThan(1), reason: 'à $width px');
      for (var i = 1; i < rects.length; i++) {
        expect(
          rects[i].left,
          greaterThanOrEqualTo(rects[i - 1].right),
          reason: 'à $width px, libellés ${i - 1} et $i',
        );
      }
      expect(tester.takeException(), isNull);
    }
  });

  test('placeBarLabels espace les libellés, le dernier compris', () {
    for (final count in <int>[7, 12, 30, 31]) {
      for (final width in <double>[200, 339, 600]) {
        const labelWidth = 40.0;
        final slots = placeBarLabels(
          count: count,
          width: width,
          labelWidth: labelWidth,
        );
        expect(slots.first.index, 0);
        for (var i = 1; i < slots.length; i++) {
          expect(
            slots[i].left - slots[i - 1].left,
            greaterThanOrEqualTo(labelWidth + WoussonSpacing.sm),
            reason: '$count barres sur $width px',
          );
        }
        for (final slot in slots) {
          expect(slot.left + labelWidth, lessThanOrEqualTo(width));
        }
      }
    }
  });
}
