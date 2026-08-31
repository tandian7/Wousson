import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wousson/app/theme/wousson_theme.dart';
import 'package:wousson/features/insights/presentation/metric_widgets.dart';

/// Un chiffre ne doit jamais deborder de sa tuile.
///
/// UNE TUILE FAIT LA MOITIE D'UN TELEPHONE. `MetricGrid` pose deux colonnes
/// sous 640 px, soit environ 160 px par tuile sur un ecran de 360. Un
/// montant en francs guineens y depasse vite : « 4 200 000 GNF » debordait
/// par la droite, et le debordement ne se voit qu'a l'ecran -- jamais dans
/// un diff.
void main() {
  Future<void> pumpTile(
    WidgetTester tester,
    Widget tile, {
    double width = 160,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: WoussonTheme.light,
        home: Scaffold(
          body: Center(
            child: SizedBox(width: width, child: tile),
          ),
        ),
      ),
    );
  }

  testWidgets('un montant long retrecit au lieu de deborder', (tester) async {
    await pumpTile(
      tester,
      const MetricTile(label: 'Cout par alveole', value: '4 200 000 GNF'),
    );

    expect(
      tester.takeException(),
      isNull,
      reason: 'un debordement ne se voit qu a l ecran, jamais dans un diff',
    );
    expect(find.text('4 200 000 GNF'), findsOneWidget);
  });

  testWidgets('le montant reste entier, il n est pas tronque', (tester) async {
    // ELLIPSE INTERDITE SUR UN MONTANT. « 4 200 0… » est pire que rien : on
    // croit lire un chiffre et on en lit un autre.
    await pumpTile(
      tester,
      const MetricTile(label: 'Depenses', value: '12 345 678 GNF'),
      width: 90,
    );

    expect(tester.takeException(), isNull);

    final rendered = tester.widget<Text>(find.text('12 345 678 GNF'));
    expect(rendered.overflow, isNot(TextOverflow.ellipsis));
  });

  testWidgets('une valeur avec unite ne deborde pas non plus', (tester) async {
    await pumpTile(
      tester,
      const MetricTile(label: 'Taux de ponte', value: '87,2', unit: '%'),
      width: 120,
    );

    expect(tester.takeException(), isNull);
    expect(find.text('%'), findsOneWidget);
  });

  testWidgets('une donnee absente affiche un tiret, jamais un zero', (
    tester,
  ) async {
    // Une donnee absente et une valeur nulle appellent des reactions
    // opposees : commander de l'aliment, ou comprendre pourquoi la ferme
    // ne produit plus.
    await pumpTile(tester, const MetricTile(label: 'Cout', value: null));

    expect(find.text('—'), findsOneWidget);
    expect(find.text('0'), findsNothing);
  });

  testWidgets('une grille etroite tient sur deux colonnes', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: WoussonTheme.light,
        home: const Scaffold(
          body: SizedBox(
            width: 360,
            child: MetricGrid(
              tiles: <Widget>[
                MetricTile(label: 'Cout par alveole', value: '4 200 000 GNF'),
                MetricTile(label: 'Alveoles produites', value: '61'),
              ],
            ),
          ),
        ),
      ),
    );

    expect(tester.takeException(), isNull);
  });
}
