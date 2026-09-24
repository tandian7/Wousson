import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../insights/presentation/insights_providers.dart';
import '../../livestock/presentation/livestock_providers.dart';
import 'collection_providers.dart';

/// Etat du direct, tel que l'ecran le dit.
enum LiveStatus { connecting, live, interrupted }

/// Ponte en direct (ADR-030) : tant qu'un ecran regarde la ferme, une
/// ecriture ailleurs fait relire le serveur.
///
/// `autoDispose` : le canal se ferme avec le dernier ecran qui l'ecoute.
final productionLiveProvider = NotifierProvider.autoDispose
    .family<ProductionLive, LiveStatus, String>(ProductionLive.new);

class ProductionLive extends Notifier<LiveStatus> {
  ProductionLive(this.farmId);

  final String farmId;

  /// Plusieurs ecritures rapprochees ne produisent qu'une relecture.
  static const Duration grouping = Duration(seconds: 2);

  @override
  LiveStatus build() {
    Timer? pending;
    var cut = false;

    final close = ref
        .watch(productionLiveFeedProvider)
        .listen(
          farmId,
          onChange: () {
            pending?.cancel();
            pending = Timer(grouping, _reread);
          },
          onStatus: (connected) {
            if (connected) {
              // Rattraper ce qui s'est ecrit pendant la coupure.
              if (cut) _reread();
              cut = false;
              state = LiveStatus.live;
            } else {
              cut = true;
              state = LiveStatus.interrupted;
            }
          },
        );

    ref.onDispose(() {
      pending?.cancel();
      close();
    });

    return LiveStatus.connecting;
  }

  void _reread() {
    ref
      ..invalidate(productionMetricsProvider)
      ..invalidate(todayCollectionProvider(farmId))
      ..invalidate(recentCollectionsProvider(farmId))
      ..invalidate(farmPopulationProvider(farmId));
  }
}
