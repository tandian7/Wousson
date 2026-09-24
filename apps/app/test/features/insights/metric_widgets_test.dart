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

  testWidgets('trente barres portent six libellés, sans débordement', (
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

    expect(find.textContaining('j'), findsNWidgets(6));
    expect(find.text('j1'), findsOneWidget);
    expect(find.text('j2'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('douze barres gardent tous leurs libellés', (tester) async {
    await pumpTile(
      tester,
      PeriodBars(
        values: List<double>.filled(12, 1),
        labels: List<String>.generate(12, (i) => 'm${i + 1}'),
      ),
      width: 312,
    );
    expect(find.textContaining('m'), findsNWidgets(12));
  });
}
