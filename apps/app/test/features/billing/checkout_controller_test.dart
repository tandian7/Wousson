import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as supabase;
import 'package:wousson/features/billing/data/billing_repository.dart';
import 'package:wousson/features/billing/data/hosted_overlay.dart';
import 'package:wousson/features/billing/domain/billing.dart';
import 'package:wousson/features/billing/presentation/billing_providers.dart';
import 'package:wousson/features/billing/presentation/checkout_controller.dart';

SubscriptionPayment paiement(String reference, PaymentStatus status) =>
    SubscriptionPayment(
      id: 'id-$reference',
      reference: reference,
      provider: 'paddle',
      status: status,
      amount: 220,
      currency: 'EUR',
      createdAt: DateTime(2026, 12, 11),
      expiresAt: DateTime(2027, 12, 11),
    );

class FakeRepository implements BillingRepository {
  FakeRepository({required this.intent});

  CheckoutIntent intent;
  Exception? startError;
  BillingInterval? requestedInterval;

  /// Ce que le serveur repond, lecture apres lecture ; la derniere se repete.
  List<Object> readings = <Object>[];
  int reads = 0;

  @override
  Future<CheckoutIntent> startCheckout({
    required String planCode,
    required String provider,
    BillingInterval interval = BillingInterval.month,
  }) async {
    requestedInterval = interval;
    if (startError case final Exception error) throw error;
    return intent;
  }

  @override
  Future<List<SubscriptionPayment>> payments({int limit = 20}) async {
    final index = reads < readings.length ? reads : readings.length - 1;
    reads++;
    final next = readings[index];
    if (next is Exception) throw next;
    return next as List<SubscriptionPayment>;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

class FakeOverlay implements HostedOverlay {
  FakeOverlay(this.outcome, {this.supported = true});

  final OverlayOutcome outcome;
  final bool supported;
  CheckoutOverlay? opened;

  @override
  bool get isSupported => supported;

  @override
  Future<OverlayOutcome> open(
    CheckoutOverlay overlay, {
    required String locale,
  }) async {
    opened = overlay;
    return outcome;
  }
}

CheckoutIntent intent({bool overlay = true, String? url}) => CheckoutIntent(
  paymentId: 'p1',
  reference: 'WSN-AAAAAA',
  provider: 'paddle',
  amount: 220,
  currency: 'EUR',
  expiresAt: DateTime(2027, 12, 11),
  hosted: true,
  checkoutUrl: url,
  overlay: overlay
      ? const CheckoutOverlay(
          clientToken: 'test_public',
          sandbox: true,
          transactionId: 'txn_1',
        )
      : null,
);

void main() {
  late FakeRepository repo;
  late List<CheckoutPhase> phases;

  ProviderContainer container(
    FakeOverlay overlay, {
    List<Uri>? opened,
    bool browserOpens = true,
  }) {
    final c = ProviderContainer(
      overrides: [
        billingRepositoryProvider.overrideWithValue(repo),
        hostedOverlayProvider.overrideWithValue(overlay),
        checkoutPollDelayProvider.overrideWithValue(Duration.zero),
        externalUrlOpenerProvider.overrideWithValue((url) async {
          opened?.add(url);
          return browserOpens;
        }),
      ],
    );
    addTearDown(c.dispose);
    phases = <CheckoutPhase>[];
    c.listen(checkoutControllerProvider, (_, next) {
      if (phases.isEmpty || phases.last != next.phase) phases.add(next.phase);
    });
    return c;
  }

  Future<void> start(ProviderContainer c, {BillingInterval? interval}) => c
      .read(checkoutControllerProvider.notifier)
      .start(
        provider: 'paddle',
        interval: interval ?? BillingInterval.month,
        locale: 'fr',
      );

  group('le paiement ne se dit confirmé que par le serveur', () {
    test('page fermée après paiement : attente, puis confirmation', () async {
      repo = FakeRepository(intent: intent())
        ..readings = <Object>[
          <SubscriptionPayment>[paiement('WSN-AAAAAA', PaymentStatus.pending)],
          <SubscriptionPayment>[paiement('WSN-AAAAAA', PaymentStatus.pending)],
          <SubscriptionPayment>[
            paiement('WSN-AAAAAA', PaymentStatus.succeeded),
          ],
        ];
      final overlay = FakeOverlay(OverlayOutcome.completed);
      final c = container(overlay);

      await start(c, interval: BillingInterval.year);

      expect(repo.requestedInterval, BillingInterval.year);
      expect(overlay.opened?.transactionId, 'txn_1');
      expect(phases, <CheckoutPhase>[
        CheckoutPhase.preparing,
        CheckoutPhase.paying,
        CheckoutPhase.confirming,
        CheckoutPhase.confirmed,
      ]);
      expect(repo.reads, 3);
    });

    test('tant que le webhook n’est pas arrivé, rien n’est confirmé', () async {
      repo = FakeRepository(intent: intent())
        ..readings = <Object>[
          <SubscriptionPayment>[paiement('WSN-AAAAAA', PaymentStatus.pending)],
        ];
      final c = container(FakeOverlay(OverlayOutcome.completed));

      await start(c);

      final state = c.read(checkoutControllerProvider);
      expect(state.phase, CheckoutPhase.confirming);
      expect(state.waitedLong, isTrue);
      expect(phases, isNot(contains(CheckoutPhase.confirmed)));
    });

    test('page fermée sans payer : retour au calme, sans message', () async {
      repo = FakeRepository(intent: intent())
        ..readings = <Object>[
          <SubscriptionPayment>[paiement('WSN-AAAAAA', PaymentStatus.pending)],
        ];
      final c = container(FakeOverlay(OverlayOutcome.closed));

      await start(c);

      expect(c.read(checkoutControllerProvider).phase, CheckoutPhase.idle);
      expect(repo.reads, 1);
    });

    test('un refus du fournisseur est dit, jamais un succès', () async {
      repo = FakeRepository(intent: intent())
        ..readings = <Object>[
          <SubscriptionPayment>[paiement('WSN-AAAAAA', PaymentStatus.failed)],
        ];
      final c = container(FakeOverlay(OverlayOutcome.completed));

      await start(c);

      final state = c.read(checkoutControllerProvider);
      expect(state.phase, CheckoutPhase.failed);
      expect(state.problem, CheckoutProblem.declined);
    });
  });

  group('réseau coupé', () {
    test('la lecture échoue : l’écran le dit, puis reprend', () async {
      repo = FakeRepository(intent: intent())
        ..readings = <Object>[
          const SocketException('coupé'),
          <SubscriptionPayment>[
            paiement('WSN-AAAAAA', PaymentStatus.succeeded),
          ],
        ];
      final c = container(FakeOverlay(OverlayOutcome.completed));

      await start(c);
      expect(c.read(checkoutControllerProvider).phase, CheckoutPhase.offline);
      expect(c.read(checkoutControllerProvider).reference, 'WSN-AAAAAA');

      await c.read(checkoutControllerProvider.notifier).recheck();
      expect(c.read(checkoutControllerProvider).phase, CheckoutPhase.confirmed);
    });

    test('la préparation échoue faute de réseau : hors ligne', () async {
      repo = FakeRepository(intent: intent())
        ..startError = const SocketException('coupé');
      final c = container(FakeOverlay(OverlayOutcome.completed));

      await start(c);

      final state = c.read(checkoutControllerProvider);
      expect(state.phase, CheckoutPhase.offline);
      expect(state.message, isNotEmpty);
    });
  });

  group('échec d’ouverture : un message, jamais une référence', () {
    test('le serveur répond 502 : le paiement n’a pas pu s’ouvrir', () async {
      repo = FakeRepository(intent: intent())
        ..startError = const supabase.FunctionException(
          status: 502,
          details: <String, dynamic>{'error': 'indisponible'},
        );
      final c = container(FakeOverlay(OverlayOutcome.completed));

      await start(c);

      final state = c.read(checkoutControllerProvider);
      expect(state.phase, CheckoutPhase.failed);
      expect(state.problem, CheckoutProblem.openFailed);
    });

    test(
      'réponse sans page de paiement : échec dit, pas de retour muet',
      () async {
        repo = FakeRepository(intent: intent(overlay: false));
        final c = container(FakeOverlay(OverlayOutcome.completed));

        await start(c);

        final state = c.read(checkoutControllerProvider);
        expect(state.phase, CheckoutPhase.failed);
        expect(state.problem, CheckoutProblem.openFailed);
      },
    );
  });

  group('Android et iOS : le navigateur, jamais la carte dans l’appli', () {
    test('sans superposition, l’adresse s’ouvre dans le navigateur', () async {
      repo = FakeRepository(
        intent: intent(overlay: false, url: 'https://pay.example.test/?x=1'),
      )..readings = <Object>[<SubscriptionPayment>[]];
      final ouvertes = <Uri>[];
      final c = container(
        FakeOverlay(OverlayOutcome.unavailable, supported: false),
        opened: ouvertes,
      );

      await start(c);

      expect(ouvertes.single.host, 'pay.example.test');
      expect(
        c.read(checkoutControllerProvider).phase,
        CheckoutPhase.confirming,
      );
    });

    test('Web, script bloqué : repli vers le navigateur', () async {
      repo = FakeRepository(intent: intent(url: 'https://pay.example.test/'))
        ..readings = <Object>[<SubscriptionPayment>[]];
      final ouvertes = <Uri>[];
      final c = container(
        FakeOverlay(OverlayOutcome.unavailable),
        opened: ouvertes,
      );

      await start(c);

      expect(ouvertes, hasLength(1));
    });

    test('Web, script bloqué et aucune adresse : l’échec est dit', () async {
      repo = FakeRepository(intent: intent());
      final c = container(FakeOverlay(OverlayOutcome.unavailable));

      await start(c);

      final state = c.read(checkoutControllerProvider);
      expect(state.phase, CheckoutPhase.failed);
      expect(state.problem, CheckoutProblem.overlayUnavailable);
    });
  });
}
