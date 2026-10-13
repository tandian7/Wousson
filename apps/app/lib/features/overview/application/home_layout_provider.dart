import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../domain/home_layout.dart';

/// La disposition de l'accueil du responsable connecte (ADR-035).
///
/// Sans organisation, ou si la lecture echoue, l'accueil garde l'ordre
/// d'origine : une preference d'affichage ne doit jamais vider la page.
final homeLayoutProvider = FutureProvider<HomeLayout>((ref) async {
  final organizationId = ref.watch(userContextProvider).value?.organizationId;
  if (organizationId == null) return HomeLayout.standard;
  return ref.watch(homeLayoutRepositoryProvider).load(organizationId);
});
