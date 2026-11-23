import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wousson/app/providers.dart';
import 'package:wousson/app/theme/wousson_theme.dart';
import 'package:wousson/core/identity/user_context.dart';
import 'package:wousson/core/permissions/roles.dart';
import 'package:wousson/features/finance/data/finance_repository.dart';
import 'package:wousson/features/finance/domain/finance.dart';
import 'package:wousson/features/finance/domain/period_closure.dart';
import 'package:wousson/features/finance/presentation/expenses_screen.dart';
import 'package:wousson/l10n/generated/app_localizations.dart';

/// Ce qu'un mois clos change a l'ecran du gestionnaire (ADR-016).
///
/// LE VERROU EST SERVEUR, ET C'EST PRECISEMENT POURQUOI CET ECRAN COMPTE.
/// Le declencheur refusera de toute facon ; ce qui se joue ici est que le
/// gestionnaire ne perde pas une saisie a l'apprendre. Un mois clos doit
/// donc etre DIT, et le geste qui echouerait ne doit pas etre propose.
void main() {
  final juillet = DateTime(2026, 7, 12);
  final aout = DateTime(2026, 8, 4);

  Expense expenseOn(
    String id,
    DateTime day, {
    FinancialStatus status = FinancialStatus.confirmed,
    int attachmentCount = 0,
  }) => Expense(
    id: id,
    organizationId: 'org',
    farmId: 'farm-1',
    category: ExpenseCategory.feed,
    amount: 750000,
    currency: 'GNF',
    incurredOn: day,
    operationId: 'op-$id',
    status: status,
    attachmentCount: attachmentCount,
  );

  Future<void> pump(
    WidgetTester tester, {
    required List<Expense> rows,
    ClosureCalendar calendar = ClosureCalendar.open,
    List<AttachmentLink> attachments = const <AttachmentLink>[],
  }) async {
    tester.view.physicalSize = const Size(420, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          financeRepositoryProvider.overrideWithValue(
            FakeFinanceRepository(
              rows: rows,
              calendar: calendar,
              attachments: attachments,
            ),
          ),
          currentFarmIdProvider.overrideWith(StubCurrentFarm.new),
          userContextProvider.overrideWith(
            (ref) async => const UserContext(
              userId: 'u',
              isPlatformAdmin: false,
              organizationId: 'org',
              organizationName: 'Ferme test',
              // Le GESTIONNAIRE : c'est lui qui tient les ecritures, donc
              // lui qui doit voir le menu, ou son absence.
              role: OrgRole.farmOperator,
              duties: <MemberDuty>{
                MemberDuty.collection,
                MemberDuty.inventory,
                MemberDuty.sales,
                MemberDuty.expenses,
              },
              status: MemberStatus.active,
              farmIds: <String>{'farm-1'},
            ),
          ),
        ],
        child: MaterialApp(
          locale: const Locale('fr'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: WoussonTheme.light,
          home: const ExpensesScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('un mois ouvert laisse corriger chaque ligne', (tester) async {
    await pump(
      tester,
      rows: <Expense>[expenseOn('juillet', juillet), expenseOn('aout', aout)],
    );

    expect(find.textContaining('est clôturé'), findsNothing);

    // Une depense CONFIRMEE porte le menu, et c'est ce que l'ADR-016
    // change : elle etait figee des sa confirmation.
    expect(find.byIcon(Icons.more_vert), findsNWidgets(2));
  });

  testWidgets('un mois clos dit qu’il l’est, et retire le geste', (
    tester,
  ) async {
    await pump(
      tester,
      rows: <Expense>[expenseOn('juillet', juillet), expenseOn('aout', aout)],
      calendar: ClosureCalendar.of(<PeriodClosure>[
        PeriodClosure(
          farmId: 'farm-1',
          month: DateTime(2026, 7),
          closedAt: DateTime(2026, 8, 3),
        ),
      ]),
    );

    // LA LIGNE DE JUILLET LE DIT. Sans elle, l'absence de menu passerait
    // pour une panne, et le gestionnaire reessaierait.
    expect(find.text('juillet 2026 est clôturé'), findsOneWidget);

    // Aout reste ouvert : la cloture ne ferme qu'un mois a la fois.
    expect(find.byIcon(Icons.more_vert), findsOneWidget);
  });

  testWidgets('une contre-passée ne se corrige pas, mois ouvert compris', (
    tester,
  ) async {
    await pump(
      tester,
      rows: <Expense>[expenseOn('r', aout, status: FinancialStatus.reversed)],
    );

    expect(find.textContaining('est clôturé'), findsNothing);
    expect(find.byIcon(Icons.more_vert), findsNothing);
  });

  // ADR-048 : une pièce s'ajoute même mois clos ; elle ne s'y retire plus.
  testWidgets('un mois clos garde ses justificatifs, sans le retrait', (
    tester,
  ) async {
    await pump(
      tester,
      rows: <Expense>[expenseOn('juillet', juillet, attachmentCount: 1)],
      calendar: ClosureCalendar.of(<PeriodClosure>[
        PeriodClosure(
          farmId: 'farm-1',
          month: DateTime(2026, 7),
          closedAt: DateTime(2026, 8, 3),
        ),
      ]),
      attachments: const <AttachmentLink>[
        AttachmentLink(
          id: 'a1',
          fileName: 'recu.jpg',
          signedUrl: 'https://example.invalid/recu.jpg',
        ),
      ],
    );

    await tester.tap(find.byIcon(Icons.attach_file));
    await tester.pumpAndSettle();

    expect(find.textContaining('ne se retirent plus'), findsOneWidget);
    expect(find.text('Ajouter une photo'), findsOneWidget);
    expect(find.byTooltip('Retirer'), findsNothing);
  });

  testWidgets('un mois ouvert laisse retirer un justificatif', (tester) async {
    await pump(
      tester,
      rows: <Expense>[expenseOn('aout', aout, attachmentCount: 1)],
      attachments: const <AttachmentLink>[
        AttachmentLink(
          id: 'a1',
          fileName: 'recu.jpg',
          signedUrl: 'https://example.invalid/recu.jpg',
        ),
      ],
    );

    await tester.tap(find.byIcon(Icons.attach_file));
    await tester.pumpAndSettle();

    expect(find.byTooltip('Retirer'), findsOneWidget);
  });

  testWidgets('« Sans justificatif » ne garde que les dépenses à compléter', (
    tester,
  ) async {
    await pump(
      tester,
      rows: <Expense>[
        expenseOn('avec', aout, attachmentCount: 2),
        expenseOn('sans', aout),
      ],
    );
    expect(find.byIcon(Icons.attach_file), findsOneWidget);

    await tester.tap(find.text('Sans justificatif'));
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.attach_file), findsNothing);
    expect(find.byIcon(Icons.add_a_photo_outlined), findsOneWidget);
  });
}

class StubCurrentFarm extends CurrentFarm {
  @override
  String? build() => 'farm-1';
}

/// Depot sans reseau : des depenses et un calendrier de cloture.
///
/// `noSuchMethod` couvre le reste du depot : cet ecran n'appelle que ces
/// deux lectures, et les ecrire toutes ferait passer le decor avant le
/// sujet du test.
class FakeFinanceRepository implements FinanceRepository {
  FakeFinanceRepository({
    required this.rows,
    required this.calendar,
    this.attachments = const <AttachmentLink>[],
  });

  final List<Expense> rows;
  final ClosureCalendar calendar;
  final List<AttachmentLink> attachments;

  @override
  Future<List<AttachmentLink>> expenseAttachments(
    String organizationId,
    String expenseId,
  ) async => attachments;

  @override
  Future<List<Expense>> expenses(
    String farmId, {
    int limit = 100,
    DateTime? month,
    DateTime? from,
    DateTime? to,
    ExpenseScope scope = ExpenseScope.all,
    bool withoutProofOnly = false,
  }) async => rows
      .where(scope.admits)
      .where((e) => !withoutProofOnly || e.attachmentCount == 0)
      .toList();

  @override
  Future<List<CurrencyTotal>> expenseTotals(
    String farmId, {
    required DateTime from,
    required DateTime to,
    ExpenseScope scope = ExpenseScope.all,
  }) async => const <CurrencyTotal>[];

  @override
  Future<ClosureCalendar> closures(String farmId) async => calendar;

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      Future<dynamic>.value(const <dynamic>[]);
}
