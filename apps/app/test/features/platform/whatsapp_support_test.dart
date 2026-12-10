import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wousson/app/theme/wousson_theme.dart';
import 'package:wousson/features/platform/data/whatsapp_support_repository.dart';
import 'package:wousson/features/platform/domain/support_conversation.dart';
import 'package:wousson/features/platform/presentation/whatsapp_support_screens.dart';
import 'package:wousson/l10n/generated/app_localizations.dart';
import 'package:wousson/shared/widgets/wousson_button.dart';

class _FakeRepository implements WhatsappSupportRepository {
  _FakeRepository(this.list, {this.replyError});

  final List<SupportConversation> list;
  final Exception? replyError;
  final List<String> sent = <String>[];

  @override
  Future<List<SupportConversation>> conversations() async => sortForDesk(list);

  @override
  Future<List<SupportMessage>> messages(String conversationId) async =>
      <SupportMessage>[
        SupportMessage(
          id: 'm1',
          conversationId: conversationId,
          inbound: true,
          body: 'Combien coûte Wousson ?',
          source: SupportSource.user,
          matchedTopic: 'prix',
          createdAt: DateTime(2026, 12, 9, 10),
        ),
        SupportMessage(
          id: 'm2',
          conversationId: conversationId,
          inbound: false,
          body: 'La formule standard coûte 22 EUR par mois.',
          source: SupportSource.bot,
          matchedTopic: 'prix',
          createdAt: DateTime(2026, 12, 9, 10, 1),
        ),
        SupportMessage(
          id: 'm3',
          conversationId: conversationId,
          inbound: true,
          body: 'Et pour trois fermes en Côte d’Ivoire ?',
          source: SupportSource.user,
          createdAt: DateTime(2026, 12, 9, 10, 2),
        ),
      ];

  @override
  Future<void> close(String conversationId) async {}

  @override
  Future<void> reply(String conversationId, String body) async {
    if (replyError != null) throw replyError!;
    sent.add(body);
  }
}

SupportConversation _conversation(
  String id, {
  SupportStatus status = SupportStatus.auto,
  Duration? sinceLastInbound,
  int unmatched = 0,
  String? userId,
}) => SupportConversation(
  id: id,
  phoneMasked: '+224 •••• $id',
  status: status,
  userId: userId,
  messageCount: 3,
  unmatchedCount: unmatched,
  lastInboundAt: sinceLastInbound == null
      ? null
      : DateTime.now().subtract(sinceLastInbound),
  lastBody: 'Dernier message $id',
);

void main() {
  group('Ordre de la liste', () {
    test('« à traiter » d’abord, puis le message reçu le plus récent', () {
      final sorted = sortForDesk(<SupportConversation>[
        _conversation('a', sinceLastInbound: const Duration(hours: 1)),
        _conversation(
          'b',
          status: SupportStatus.toHandle,
          sinceLastInbound: const Duration(days: 3),
        ),
        _conversation('c'),
        _conversation('d', sinceLastInbound: const Duration(minutes: 5)),
        _conversation(
          'e',
          status: SupportStatus.toHandle,
          sinceLastInbound: const Duration(hours: 2),
        ),
      ]);

      expect(sorted.map((c) => c.id), <String>['e', 'b', 'd', 'a', 'c']);
    });

    test('la fenêtre de réponse se ferme après 24 heures', () {
      final now = DateTime.now();
      expect(
        _conversation(
          'a',
          sinceLastInbound: const Duration(hours: 23),
        ).canReply(now),
        isTrue,
      );
      expect(
        _conversation(
          'a',
          sinceLastInbound: const Duration(hours: 25),
        ).canReply(now),
        isFalse,
      );
      expect(_conversation('a').canReply(now), isFalse);
    });

    test('la vue se lit telle que PostgREST la transmet', () {
      final conversation = SupportConversation.fromJson(const <String, Object?>{
        'id': 'x',
        'phone_masked': '+224 •••• 12',
        'user_id': null,
        'status': 'a_traiter',
        'last_inbound_at': '2026-12-10T08:00:00Z',
        'message_count': 4,
        'unmatched_count': 2,
        'last_body': 'Bonjour',
      });
      expect(conversation.status, SupportStatus.toHandle);
      expect(conversation.unmatchedCount, 2);
      expect(conversation.isLinked, isFalse);
    });
  });

  Future<_FakeRepository> pump(
    WidgetTester tester,
    Widget screen,
    List<SupportConversation> list, {
    Exception? replyError,
  }) async {
    tester.view
      ..physicalSize = const Size(500, 1400)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final repository = _FakeRepository(list, replyError: replyError);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          whatsappSupportRepositoryProvider.overrideWithValue(repository),
        ],
        child: MaterialApp(
          locale: const Locale('fr'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: WoussonTheme.light,
          home: Scaffold(body: screen),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return repository;
  }

  WoussonButton sendButton(WidgetTester tester) => tester.widget<WoussonButton>(
    find.widgetWithText(WoussonButton, 'Envoyer'),
  );

  group('Liste', () {
    testWidgets('badges, compte relié et pluriel des messages non compris', (
      tester,
    ) async {
      await pump(tester, const WhatsappSupportScreen(), <SupportConversation>[
        _conversation('1', sinceLastInbound: const Duration(hours: 1)),
        _conversation(
          '2',
          status: SupportStatus.toHandle,
          sinceLastInbound: const Duration(hours: 5),
          unmatched: 2,
          userId: 'u',
        ),
        _conversation(
          '3',
          status: SupportStatus.closed,
          sinceLastInbound: const Duration(days: 2),
          unmatched: 1,
        ),
      ]);

      expect(tester.takeException(), isNull);
      expect(find.text('À traiter'), findsOneWidget);
      expect(find.text('Assistant'), findsOneWidget);
      expect(find.text('Close'), findsOneWidget);
      expect(find.text('Compte relié'), findsOneWidget);
      expect(find.text('2 messages non compris'), findsOneWidget);
      expect(find.text('1 message non compris'), findsOneWidget);

      // La conversation à traiter vient en tête.
      final top = tester.getTopLeft(find.text('+224 •••• 2')).dy;
      expect(top, lessThan(tester.getTopLeft(find.text('+224 •••• 1')).dy));
    });

    testWidgets('sans conversation, l’écran le dit', (tester) async {
      await pump(
        tester,
        const WhatsappSupportScreen(),
        const <SupportConversation>[],
      );
      expect(find.text('Aucune conversation'), findsOneWidget);
    });
  });

  group('Détail', () {
    testWidgets('fenêtre fermée : pas de réponse possible', (tester) async {
      await pump(
        tester,
        const WhatsappConversationScreen(conversationId: 'old'),
        <SupportConversation>[
          _conversation(
            'old',
            status: SupportStatus.toHandle,
            sinceLastInbound: const Duration(hours: 30),
          ),
        ],
      );

      expect(tester.takeException(), isNull);
      expect(find.textContaining('Fenêtre fermée'), findsOneWidget);
      expect(sendButton(tester).onPressed, isNull);
      expect(find.text('Clore'), findsOneWidget);
      // Le message entrant sans sujet est signalé, pas l'autre.
      expect(find.text('Non compris'), findsOneWidget);
      expect(find.text('Assistant'), findsOneWidget);
    });

    testWidgets('fenêtre ouverte : la réponse part', (tester) async {
      final repository = await pump(
        tester,
        const WhatsappConversationScreen(conversationId: 'new'),
        <SupportConversation>[
          _conversation('new', sinceLastInbound: const Duration(hours: 1)),
        ],
      );

      expect(find.textContaining('Fenêtre fermée'), findsNothing);
      expect(sendButton(tester).onPressed, isNull);
      await tester.enterText(find.byType(TextField), 'Bonjour, je regarde.');
      await tester.pump();
      expect(sendButton(tester).onPressed, isNotNull);

      await tester.tap(find.text('Envoyer'));
      await tester.pumpAndSettle();
      expect(repository.sent, <String>['Bonjour, je regarde.']);
    });

    testWidgets('le serveur dit la fenêtre fermée : l’écran le reprend', (
      tester,
    ) async {
      await pump(
        tester,
        const WhatsappConversationScreen(conversationId: 'new'),
        <SupportConversation>[
          _conversation('new', sinceLastInbound: const Duration(hours: 1)),
        ],
        replyError: const SupportReplyWindowClosed(),
      );

      await tester.enterText(find.byType(TextField), 'Bonjour');
      await tester.pump();
      await tester.tap(find.text('Envoyer'));
      await tester.pumpAndSettle();

      expect(find.textContaining('Fenêtre fermée'), findsOneWidget);
      expect(sendButton(tester).onPressed, isNull);
    });

    testWidgets('un échec laisse le texte dans le champ', (tester) async {
      await pump(
        tester,
        const WhatsappConversationScreen(conversationId: 'new'),
        <SupportConversation>[
          _conversation('new', sinceLastInbound: const Duration(hours: 1)),
        ],
        replyError: const SupportReplyFailure('Envoi refusé.'),
      );

      await tester.enterText(find.byType(TextField), 'Bonjour');
      await tester.pump();
      await tester.tap(find.text('Envoyer'));
      await tester.pumpAndSettle();

      expect(find.text('Envoi refusé.'), findsOneWidget);
      expect(find.text('Bonjour'), findsOneWidget);
    });
  });
}
