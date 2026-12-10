import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wousson/features/whatsapp/presentation/whatsapp_section.dart';
import 'package:wousson/l10n/generated/app_localizations.dart';

/// Saisir par WhatsApp (ADR-052).
void main() {
  testWidgets(
    'sans numéro Wousson configuré, l’écran dit que ce n’est pas ouvert',
    (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            myWhatsappPhoneProvider.overrideWith((ref) async => null),
          ],
          child: MaterialApp(
            locale: const Locale('fr'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const Scaffold(body: WhatsappSection()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Saisir par WhatsApp'), findsOneWidget);
      expect(
        find.text('La saisie par WhatsApp n’est pas encore ouverte.'),
        findsOneWidget,
      );
      expect(find.text('Relier mon WhatsApp'), findsNothing);
    },
  );
}
