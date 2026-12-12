import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wousson/app/theme/wousson_theme.dart';
import 'package:wousson/l10n/generated/app_localizations.dart';
import 'package:wousson/shared/widgets/wousson_date_field.dart';

/// Apres le calendrier, un seul clic suffit pour saisir.
///
/// Recette du 12 decembre : le premier clic dans un champ, juste apres le
/// choix d'une date, ne prenait pas. Le calendrier rendait la main au champ
/// qui l'avait avant lui.
void main() {
  testWidgets('le calendrier ne rend pas la main au champ précédent, et le '
      'champ suivant la prend au premier toucher', (tester) async {
    final before = FocusNode();
    final after = FocusNode();
    addTearDown(before.dispose);
    addTearDown(after.dispose);
    final now = DateTime.now();
    var day = DateTime(now.year, now.month - 1);

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('fr'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: WoussonTheme.light,
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) => Column(
              children: <Widget>[
                TextField(focusNode: before),
                WoussonDateField(
                  label: 'Date',
                  value: day,
                  enabled: true,
                  onPicked: (picked) => setState(() => day = picked),
                ),
                TextField(focusNode: after),
              ],
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.byType(TextField).first);
    await tester.pump();
    expect(before.hasFocus, isTrue);

    await tester.tap(find.byType(WoussonDateField));
    await tester.pumpAndSettle();
    await tester.tap(find.text('5'));
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();

    expect(day, DateTime(now.year, now.month - 1, 5));
    expect(before.hasFocus, isFalse);

    await tester.tap(find.byType(TextField).last);
    await tester.pump();
    expect(after.hasFocus, isTrue);
  });
}
