import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wousson/app/providers.dart';
import 'package:wousson/app/theme/wousson_theme.dart';
import 'package:wousson/core/identity/user_context.dart';
import 'package:wousson/core/permissions/roles.dart';
import 'package:wousson/features/contacts/domain/contact.dart';
import 'package:wousson/features/contacts/presentation/contact_field.dart';
import 'package:wousson/features/contacts/presentation/contacts_providers.dart';
import 'package:wousson/l10n/generated/app_localizations.dart';

const _ibrahim = Contact(
  id: 'c1',
  organizationId: 'org',
  name: 'Ibrâhîm Camara',
  phone: '+224622123456',
  isCustomer: true,
  isSupplier: false,
);

Future<Contact?> _pump(
  WidgetTester tester, {
  Set<MemberDuty> duties = const <MemberDuty>{MemberDuty.sales},
}) async {
  Contact? chosen;
  final name = TextEditingController();
  addTearDown(name.dispose);

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        contactsProvider.overrideWith((ref) async => <Contact>[_ibrahim]),
        userContextProvider.overrideWith(
          (ref) async => UserContext(
            userId: 'u',
            isPlatformAdmin: false,
            organizationId: 'org',
            organizationName: 'Ferme test',
            role: OrgRole.farmOperator,
            duties: duties,
            status: MemberStatus.active,
            farmIds: const <String>{'farm-1'},
          ),
        ),
      ],
      child: MaterialApp(
        locale: const Locale('fr'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: WoussonTheme.light,
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) => ContactField(
              role: ContactRole.customer,
              label: 'Client',
              selected: chosen,
              nameController: name,
              onSelected: (c) => setState(() => chosen = c),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return chosen;
}

void main() {
  testWidgets('« ibr » propose Ibrâhîm, et la création de la fiche', (
    tester,
  ) async {
    await _pump(tester);
    await tester.tap(find.byType(TextField));
    await tester.enterText(find.byType(TextField), 'ibr');
    await tester.pumpAndSettle();

    expect(find.text('Ibrâhîm Camara'), findsOneWidget);
    expect(find.text('Créer la fiche « ibr »'), findsOneWidget);
  });

  testWidgets('choisir une suggestion affiche la fiche retenue', (
    tester,
  ) async {
    await _pump(tester);
    await tester.tap(find.byType(TextField));
    await tester.enterText(find.byType(TextField), 'camara');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ibrâhîm Camara'));
    await tester.pumpAndSettle();

    expect(find.byType(InputChip), findsOneWidget);
    expect(find.textContaining('+224622123456'), findsOneWidget);
  });

  testWidgets('sans bloc d’écriture, pas d’option de création', (tester) async {
    await _pump(tester, duties: const <MemberDuty>{});
    await tester.tap(find.byType(TextField));
    await tester.enterText(find.byType(TextField), 'ibr');
    await tester.pumpAndSettle();

    expect(find.textContaining('Créer la fiche'), findsNothing);
  });
}
