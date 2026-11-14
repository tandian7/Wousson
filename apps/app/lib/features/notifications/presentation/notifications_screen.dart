import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/wousson_colors.dart';
import '../../../app/theme/wousson_theme.dart';
import '../../../core/errors/server_messages.dart';
import '../../../core/i18n/l10n.dart';
import '../../../shared/widgets/wousson_button.dart';
import '../../../shared/widgets/wousson_empty_state.dart';
import '../../../shared/widgets/wousson_error_state.dart';
import '../../../shared/widgets/wousson_icon.dart';
import '../../../shared/widgets/wousson_list_row.dart';
import '../../../shared/widgets/wousson_loader.dart';
import '../domain/app_notification.dart';
import 'notifications_providers.dart';

/// Les alertes de l'utilisateur.
///
/// LES NON LUES D'ABORD. C'est l'ordre dans lequel on ouvre une boite : ce
/// qu'on n'a pas vu, puis le reste. Trier par date seule aurait noye une
/// alerte du matin sous celles de la veille deja traitees.
///
/// RIEN N'EST MARQUE LU AUTOMATIQUEMENT A L'OUVERTURE. Une liste parcourue
/// des yeux n'est pas une liste traitee ; c'est un geste explicite.
class NotificationsScreen extends ConsumerWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notifications = ref.watch(notificationsProvider);

    return notifications.when(
      loading: () => WoussonLoader(message: context.l10n.notifLoading),
      error: (error, _) => WoussonErrorState(
        title: context.l10n.notifUnavailableTitle,
        description: context.l10n.notifUnavailableDescription,
        details: '$error',
        onRetry: () => ref.invalidate(notificationsProvider),
      ),
      data: (items) => _List(items: items),
    );
  }
}

class _List extends ConsumerWidget {
  const _List({required this.items});

  final List<AppNotification> items;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (items.isEmpty) {
      return WoussonEmptyState(
        title: context.l10n.notifEmptyTitle,
        description: context.l10n.notifEmptyDescription,
        icon: Icons.notifications_none,
        actionLabel: context.l10n.notifSettings,
        onAction: () => context.go('/parametres?tab=notifications'),
      );
    }

    final unread = items.where((item) => item.isUnread).length;

    return RefreshIndicator(
      // LES ALERTES SE CALCULENT A L'OUVERTURE, PAS EN CONTINU. Sans ce
      // geste, une creance echue a midi n'apparaitrait qu'au redemarrage
      // suivant : le provider produit et lit une fois, puis reste en cache.
      onRefresh: () async {
        ref.invalidate(notificationsProvider);
        await ref.read(notificationsProvider.future);
      },
      child: ListView(
        padding: const EdgeInsets.all(WoussonSpacing.lg),
        children: <Widget>[
          if (unread > 0) ...<Widget>[
            Align(
              alignment: Alignment.centerLeft,
              child: WoussonButton.secondary(
                label: unread == 1
                    ? context.l10n.notifMarkOneRead
                    : context.l10n.notifMarkAllRead(unread),
                icon: Icons.done_all,
                onPressed: () async {
                  await ref.read(notificationsRepositoryProvider).markRead();
                  ref.invalidate(notificationsProvider);
                },
              ),
            ),
            const SizedBox(height: WoussonSpacing.md),
          ],
          for (final item in items) _Card(notification: item),
        ],
      ),
    );
  }
}

class _Card extends ConsumerWidget {
  const _Card({required this.notification});

  final AppNotification notification;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final unread = notification.isUnread;

    return WoussonListRow(
      onTap: unread
          ? () async {
              await ref
                  .read(notificationsRepositoryProvider)
                  .markRead(ids: <String>[notification.id]);
              ref.invalidate(notificationsProvider);
            }
          : null,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          WoussonIcon(
            notification.kind.glyph,
            size: 22,
            // Une alerte lue n'a plus a attirer l'oeil : elle reste
            // consultable, elle ne reclame plus rien.
            color: unread ? WoussonColors.bluePrimary : WoussonColors.textMuted,
          ),
          const SizedBox(width: WoussonSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  translateServerMessage(notification.title, context.l10n),
                  style: theme.textTheme.bodyLarge?.copyWith(
                    fontWeight: unread ? FontWeight.w600 : FontWeight.w400,
                  ),
                ),
                const SizedBox(height: WoussonSpacing.xs),
                Text(
                  translateServerMessage(notification.body, context.l10n),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: WoussonColors.textMuted,
                  ),
                ),
              ],
            ),
          ),
          if (unread) ...<Widget>[
            const SizedBox(width: WoussonSpacing.sm),
            const Padding(
              padding: EdgeInsets.only(top: 6),
              child: Icon(
                Icons.circle,
                size: 8,
                color: WoussonColors.bluePrimary,
              ),
            ),
          ],
          IconButton(
            tooltip: context.l10n.notifDelete,
            icon: const Icon(Icons.delete_outline),
            color: WoussonColors.textMuted,
            onPressed: () => _dismiss(context, ref),
          ),
        ],
      ),
    );
  }

  /// La ligne ne quitte l'écran qu'une fois le serveur d'accord : un échec
  /// se dit, et l'alerte reste.
  Future<void> _dismiss(BuildContext context, WidgetRef ref) async {
    final messenger = ScaffoldMessenger.maybeOf(context);
    final failed = context.l10n.notifDeleteFailed;
    try {
      await ref.read(notificationsRepositoryProvider).dismiss(<String>[
        notification.id,
      ]);
      ref.invalidate(notificationsProvider);
    } on Object {
      messenger?.showSnackBar(SnackBar(content: Text(failed)));
    }
  }
}

/// La cloche de la barre haute, avec le compte des non lues.
///
/// LE COMPTE VIENT DE LA MEME LISTE QUE L'ECRAN. Un second appel dedie
/// aurait pu afficher trois quand l'ecran en montre deux, et il n'y aurait
/// eu aucun moyen de savoir lequel disait vrai.
class NotificationBell extends ConsumerWidget {
  const NotificationBell({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final unread = ref.watch(unreadNotificationsProvider);

    return IconButton(
      tooltip: unread == 0
          ? context.l10n.navAlerts
          : context.l10n.notifUnreadTooltip(unread),
      onPressed: () => context.go('/notifications'),
      icon: Stack(
        clipBehavior: Clip.none,
        children: <Widget>[
          const Icon(Icons.notifications_none),
          if (unread > 0)
            Positioned(
              right: -2,
              top: -2,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                constraints: const BoxConstraints(minWidth: 16),
                decoration: const BoxDecoration(
                  color: WoussonColors.redAccent,
                  shape: BoxShape.rectangle,
                  borderRadius: BorderRadius.all(Radius.circular(8)),
                ),
                child: Text(
                  // Au-dela de neuf, le nombre exact n'aide plus a decider.
                  unread > 9 ? '9+' : '$unread',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: WoussonColors.white,
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
