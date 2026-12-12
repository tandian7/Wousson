import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wousson/l10n/generated/app_localizations.dart';
import 'package:wousson/shared/widgets/wousson_counter.dart';

/// Une frappe hors bornes ne se ramene jamais en silence : en recette,
/// « 1000 » restait affiche pendant que 495 mortes partaient au serveur.
void main() {
  Future<List<int>> pump(WidgetTester tester) async {
    final received = <int>[];
    var value = 1;
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('fr'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) => WoussonCounter(
              value: value,
              minimum: 1,
              maximum: 495,
              onChanged: (v) => setState(() {
                value = v;
                received.add(v);
              }),
            ),
          ),
        ),
      ),
    );
    return received;
  }

  testWidgets('au-dessus du maximum : le champ montre la borne et le dit', (
    tester,
  ) async {
    final received = await pump(tester);

    await tester.enterText(find.byType(TextField), '1000');
    await tester.pump();

    expect(received.last, 495);
    expect(find.widgetWithText(TextField, '495'), findsOneWidget);
    expect(find.text('1000'), findsNothing);
    expect(find.text('Ramené à 495, le maximum possible ici.'), findsOneWidget);
  });

  testWidgets('sous le minimum : ramené au plancher, et dit', (tester) async {
    final received = await pump(tester);

    await tester.enterText(find.byType(TextField), '0');
    await tester.pump();

    expect(received, isEmpty, reason: 'la valeur reste 1, deja en place');
    expect(find.widgetWithText(TextField, '1'), findsOneWidget);
    expect(find.text('Ramené à 1, le minimum possible ici.'), findsOneWidget);
  });

  testWidgets('une frappe dans les bornes efface le message', (tester) async {
    await pump(tester);

    await tester.enterText(find.byType(TextField), '1000');
    await tester.pump();
    await tester.enterText(find.byType(TextField), '12');
    await tester.pump();

    expect(find.textContaining('Ramené'), findsNothing);
  });
}
