import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../data/notifications_repository.dart';
import '../domain/app_notification.dart';

final notificationsRepositoryProvider = Provider<NotificationsRepository>((
  ref,
) {
  return SupabaseNotificationsRepository(ref.watch(supabaseClientProvider));
});

/// La boite de l'utilisateur, produite puis lue.
///
/// LA PRODUCTION PRECEDE LA LECTURE, dans le meme provider. La pile n'a pas
/// d'ordonnanceur : si le client ne demandait pas le calcul, la liste
/// resterait celle de la derniere ouverture, et une creance echue hier ne
/// serait jamais signalee.
///
/// UN ECHEC DE PRODUCTION N'EMPECHE PAS DE LIRE. Mieux vaut la liste
/// d'hier qu'un ecran d'erreur : les alertes deja produites restent utiles.
final notificationsProvider = FutureProvider<List<AppNotification>>((
  ref,
) async {
  // LA BOITE APPARTIENT AU COMPTE CONNECTE. Sans cette dependance, elle
  // survivait a la deconnexion : sur un telephone partage, le compte
  // suivant lisait les alertes du precedent jusqu'au rechargement (essai
  // du 21 novembre 2026). Changer de compte la relit ; aucun compte, rien.
  final userId = ref.watch(authUserProvider.select((user) => user.value?.id));
  if (userId == null) return const <AppNotification>[];

  final repository = ref.watch(notificationsRepositoryProvider);

  try {
    await repository.refresh();
  } on Object {
    // Volontairement silencieux : la lecture qui suit dira l'etat reel.
  }

  return repository.list();
});

/// Nombre d'alertes non lues. Sert la pastille de la barre.
final unreadNotificationsProvider = Provider<int>((ref) {
  return ref
          .watch(notificationsProvider)
          .value
          ?.where((notification) => notification.isUnread)
          .length ??
      0;
});

final notificationPreferencesProvider =
    FutureProvider<List<NotificationPreference>>((ref) {
      final userId = ref.watch(
        authUserProvider.select((user) => user.value?.id),
      );
      if (userId == null) {
        return Future.value(const <NotificationPreference>[]);
      }
      return ref.watch(notificationsRepositoryProvider).preferences();
    });
