import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wousson/l10n/generated/app_localizations.dart';
import 'package:wousson/shared/widgets/brand/wousson_logo.dart';

Widget _host(Widget child) => MaterialApp(
  locale: const Locale('fr'),
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  home: Scaffold(body: Center(child: child)),
);

void main() {
  group('WoussonLogo', () {
    testWidgets('la forme seule n’affiche pas le mot', (tester) async {
      await tester.pumpWidget(_host(const WoussonLogo.mark(height: 40)));
      expect(find.byType(Image), findsOneWidget);
      expect(find.text('Wousson'), findsNothing);
    });

    testWidgets('les declinaisons horizontale et verticale affichent le mot', (
      tester,
    ) async {
      for (final logo in const <WoussonLogo>[
        WoussonLogo.horizontal(height: 40),
        WoussonLogo.vertical(height: 40),
      ]) {
        await tester.pumpWidget(_host(logo));
        expect(find.text('Wousson'), findsOneWidget);
      }
    });

    testWidgets('le ratio 4 pour 5 de la forme est preserve', (tester) async {
      await tester.pumpWidget(
        _host(const WoussonLogo.mark(height: 50, applyClearSpace: false)),
      );
      final size = tester.getSize(find.byType(Image));
      expect(size.height, 50);
      expect(size.width, closeTo(40, 0.01));
    });

    testWidgets('la zone de respect vaut une demi hauteur sur chaque côté', (
      tester,
    ) async {
      await tester.pumpWidget(_host(const WoussonLogo.mark(height: 40)));
      final padding = tester.widget<Padding>(find.byType(Padding).first);
      expect(padding.padding, const EdgeInsets.all(20));
    });

    testWidgets('une hauteur sous 16 px declenche une assertion', (
      tester,
    ) async {
      await tester.pumpWidget(_host(const WoussonLogo.mark(height: 12)));
      expect(tester.takeException(), isAssertionError);
    });

    testWidgets('le mot ignore la mise à l’echelle du texte système', (
      tester,
    ) async {
      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(2.5)),
          child: _host(const WoussonLogo.horizontal(height: 40)),
        ),
      );
      final word = tester.widget<Text>(find.text('Wousson'));
      expect(word.textScaler, TextScaler.noScaling);
    });

    testWidgets('l’écart marque-mot suit le README : moitié de la largeur', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(
          const WoussonLogo.horizontal(height: 100, applyClearSpace: false),
        ),
      );
      final gap = tester.widget<SizedBox>(find.byType(SizedBox).first);
      expect(
        gap.width,
        closeTo(40, 0.01),
        reason:
            'largeur de la forme = 0,8 x 100 = 80. Moitié = 40. '
            'Voir wousson-logo/README.md',
      );
    });

    testWidgets('l’interlettrage du mot est négatif, jamais positif', (
      tester,
    ) async {
      await tester.pumpWidget(_host(const WoussonLogo.horizontal(height: 70)));
      final word = tester.widget<Text>(find.text('Wousson'));
      expect(word.style!.fontWeight, FontWeight.w800);
      expect(word.style!.letterSpacing, lessThan(0));
      expect(word.style!.letterSpacing, closeTo(70 * (40 / 70) * -0.03, 0.001));
    });
  });
}
