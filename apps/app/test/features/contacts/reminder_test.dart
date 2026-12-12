import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wousson/app/providers.dart';
import 'package:wousson/core/permissions/access_control.dart';
import 'package:wousson/core/permissions/access_scope.dart';
import 'package:wousson/core/permissions/roles.dart';
import 'package:wousson/features/contacts/domain/contact.dart';
import 'package:wousson/features/contacts/domain/receivable_reminder.dart';
import 'package:wousson/features/contacts/presentation/contacts_providers.dart';
import 'package:wousson/features/contacts/presentation/reminder_button.dart';
import 'package:wousson/l10n/generated/app_localizations.dart';
import 'package:wousson/l10n/generated/app_localizations_en.dart';
import 'package:wousson/l10n/generated/app_localizations_fr.dart';

/// La relance (ADR-050).
void main() {
  final sales = <UnpaidSale>[
    UnpaidSale(
      farmId: 'f2',
      occurredOn: DateTime(2026, 11, 20),
      outstanding: 40000,
      currency: 'GNF',
    ),
    UnpaidSale(
      farmId: 'f1',
      occurredOn: DateTime(2026, 10, 5),
      outstanding: 100000,
      currency: 'GNF',
    ),
  ];

  String message(AppLocalizations l, {String? signature}) =>
      composeReminderMessage(
        l: l,
        customerName: 'Aïssatou Condé',
        sales: sales,
        farmNames: const <String, String>{'f1': 'Ferme A', 'f2': 'Ferme B'},
        day: (d) => '${d.day}/${d.month}/${d.year}',
        amount: (a, c) => '${a.toInt()} $c',
        signature: signature,
      );

  group('le message', () {
    test('liste chaque vente, de la plus ancienne, puis le total', () {
      final text = message(AppLocalizationsFr(), signature: 'Ferme de Kindia');
      expect(
        text,
        'Bonjour Aïssatou Condé,\n'
        '\n'
        'Sauf erreur de notre part, il reste à régler :\n'
        '- 5/10/2026, Ferme A : 100000 GNF\n'
        '- 20/11/2026, Ferme B : 40000 GNF\n'
        '\n'
        'Total : 140000 GNF\n'
        '\n'
        'Merci de nous dire quand vous pourrez régler.\n'
        'Ferme de Kindia',
      );
    });

    test('s’écrit dans la langue du compte', () {
      final text = message(AppLocalizationsEn());
      expect(text, startsWith('Hello Aïssatou Condé,'));
      expect(text, contains('Total: 140000 GNF'));
    });

    test('sans fiche entreprise, il n’a pas de signature', () {
      expect(message(AppLocalizationsFr()), endsWith('pourrez régler.'));
    });
  });

  group('le canal', () {
    test('WhatsApp vise le numéro sans « + », le texte encodé', () {
      final uri = ReminderChannel.whatsapp.uri('+224622000000', 'Total : 1 €');
      expect(uri.host, 'wa.me');
      expect(uri.path, '/224622000000');
      expect(uri.queryParameters['text'], 'Total : 1 €');
    });

    test('le SMS porte le message dans son corps', () {
      final uri = ReminderChannel.sms.uri('+224622000000', 'Bonjour');
      expect(uri.scheme, 'sms');
      expect(uri.path, '+224622000000');
      expect(uri.queryParameters['body'], 'Bonjour');
    });
  });

  test('une relance de moins de 24 heures est récente', () {
    final r = ReceivableReminder(
      id: 'r',
      contactId: 'c',
      channel: ReminderChannel.sms,
      outstandingAmount: 1,
      currency: 'GNF',
      createdAt: DateTime(2026, 12, 6, 10),
    );
    expect(r.isRecent(DateTime(2026, 12, 7, 9)), isTrue);
    expect(r.isRecent(DateTime(2026, 12, 7, 11)), isFalse);
  });

  group('le bouton', () {
    Future<void> pump(
      WidgetTester tester, {
      required Contact contact,
      OrgRole role = OrgRole.farmManager,
      ReceivableReminder? last,
      bool nothingDue = false,
    }) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            accessProvider.overrideWithValue(
              AccessControl(
                AccessScope(
                  userId: 'u',
                  organizationId: 'org',
                  role: role,
                  status: MemberStatus.active,
                  farmIds: const <String>{'f1'},
                ),
              ),
            ),
            contactsProvider.overrideWith((ref) async => <Contact>[contact]),
            lastRemindersProvider.overrideWith(
              (ref) async => <String, ReceivableReminder>{contact.id: ?last},
            ),
          ],
          child: MaterialApp(
            locale: const Locale('fr'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: Column(
                children: <Widget>[
                  ReminderButton(contactId: contact.id, nothingDue: nothingDue),
                  LastReminderLine(contactId: contact.id),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    Contact client({String? phone}) => Contact(
      id: 'c1',
      organizationId: 'org',
      name: 'Boutique Kaba',
      phone: phone,
      isCustomer: true,
      isSupplier: false,
    );

    testWidgets(
      'une fiche sans téléphone désactive le bouton et dit pourquoi',
      (tester) async {
        await pump(tester, contact: client());
        final button = tester.widget<OutlinedButton>(
          find.byType(OutlinedButton),
        );
        expect(button.onPressed, isNull);
        expect(
          find.text('Ajoutez un numéro à la fiche pour relancer ce client.'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'rien de dû : le bouton reste visible, éteint, et dit pourquoi',
      (tester) async {
        await pump(
          tester,
          contact: client(phone: '+224622000000'),
          nothingDue: true,
        );
        final button = tester.widget<OutlinedButton>(
          find.byType(OutlinedButton),
        );
        expect(button.onPressed, isNull);
        expect(
          find.text('Rien à relancer : ce client ne doit rien.'),
          findsOneWidget,
        );
      },
    );

    testWidgets('avec un téléphone, le responsable peut relancer', (
      tester,
    ) async {
      await pump(tester, contact: client(phone: '+224622000000'));
      final button = tester.widget<OutlinedButton>(find.byType(OutlinedButton));
      expect(button.onPressed, isNotNull);
    });

    testWidgets('la dernière relance s’affiche avec son auteur', (
      tester,
    ) async {
      await pump(
        tester,
        contact: client(phone: '+224622000000'),
        last: ReceivableReminder(
          id: 'r',
          contactId: 'c1',
          channel: ReminderChannel.whatsapp,
          outstandingAmount: 1,
          currency: 'GNF',
          createdAt: DateTime.now(),
          authorName: 'Mariama',
        ),
      );
      expect(find.text('Relancé aujourd’hui par Mariama'), findsOneWidget);
    });
  });
}
