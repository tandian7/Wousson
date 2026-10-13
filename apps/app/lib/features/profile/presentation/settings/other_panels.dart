import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/providers.dart';
import '../../../../app/theme/wousson_colors.dart';
import '../../../../app/theme/wousson_theme.dart';
import '../../../../core/errors/user_message.dart';
import '../../../../core/i18n/l10n.dart';
import '../../../../core/permissions/permissions.dart';
import '../../../../shared/widgets/wousson_button.dart';
import '../../../../shared/widgets/wousson_icon.dart';
import '../../../../shared/widgets/wousson_notification.dart';
import '../../../notifications/domain/app_notification.dart';
import '../../../notifications/presentation/notifications_providers.dart';
import 'settings_shared.dart';

/// Ce dont on veut etre prevenu, et par quel canal.
///
/// LES REGLAGES SONT REELS, PAS DECORATIFS. Chaque interrupteur ecrit dans
/// `notification_preferences` et coupe reellement la production de
/// l'alerte : `refresh_notifications` lit cette table avant d'inserer.
///
/// LES ALERTES QUI NE CONCERNENT PAS LE ROLE NE SONT PAS LISTEES. Le
/// serveur refuse de les enregistrer, et proposer un interrupteur qui
/// repond par une erreur serait pire que ne rien proposer.
///
/// UN SEUL CANAL EST EN SERVICE. L'e-mail et le SMS engagent un
/// fournisseur et un cout par message ; tant qu'aucun n'est branche, les
/// afficher actifs ferait croire a un envoi qui n'a pas lieu.
class NotificationsPanel extends ConsumerWidget {
  const NotificationsPanel({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final preferences = ref.watch(notificationPreferencesProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        PanelHeader(title: context.l10n.settingsTabNotifications),

        preferences.when(
          loading: () => const Padding(
            padding: EdgeInsets.symmetric(vertical: WoussonSpacing.lg),
            child: LinearProgressIndicator(),
          ),
          error: (error, _) => WoussonNotification.error(
            message: describeFailure(
              error,
              action: context.l10n.notifPrefsReadFailedAction,
            ).message,
            onDismiss: () => ref.invalidate(notificationPreferencesProvider),
          ),
          data: (rows) => _Matrix(rows: rows),
        ),
      ],
    );
  }
}

class _Matrix extends ConsumerStatefulWidget {
  const _Matrix({required this.rows});

  final List<NotificationPreference> rows;

  @override
  ConsumerState<_Matrix> createState() => _MatrixState();
}

class _MatrixState extends ConsumerState<_Matrix> {
  /// L'alerte en cours d'enregistrement. Deux bascules simultanees sur la
  /// meme ligne se marcheraient dessus.
  NotificationKind? _saving;
  String? _error;

  Future<void> _toggle(NotificationKind kind, bool enabled) async {
    setState(() {
      _saving = kind;
      _error = null;
    });

    try {
      await ref
          .read(notificationsRepositoryProvider)
          .setPreference(
            kind: kind,
            channel: NotificationChannel.inApp,
            enabled: enabled,
          );
      ref.invalidate(notificationPreferencesProvider);
      // La liste depend du reglage : couper une alerte doit vider ce
      // qu'elle aurait produit au prochain passage.
      ref.invalidate(notificationsProvider);
    } on Object catch (error) {
      if (!mounted) return;
      setState(
        () => _error = describeFailure(
          error,
          action: context.l10n.notifPrefSaveFailedAction,
        ).message,
      );
    } finally {
      if (mounted) setState(() => _saving = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    final mine = widget.rows
        .where(
          (row) => row.concerned && row.channel == NotificationChannel.inApp,
        )
        .toList(growable: false);

    if (mine.isEmpty) {
      return Text(
        context.l10n.notifPrefsNoneForRole,
        style: theme.textTheme.bodySmall?.copyWith(
          color: WoussonColors.textMuted,
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        if (_error != null) ...<Widget>[
          WoussonNotification.error(
            message: _error!,
            onDismiss: () => setState(() => _error = null),
          ),
          const SizedBox(height: WoussonSpacing.md),
        ],
        for (final row in mine)
          SwitchListTile.adaptive(
            contentPadding: EdgeInsets.zero,
            value: row.enabled,
            onChanged: _saving == null
                ? (value) => _toggle(row.kind, value)
                : null,
            title: Text(
              row.kind.labelIn(context.l10n),
              style: theme.textTheme.bodyLarge,
            ),
            secondary: WoussonIcon(
              row.kind.glyph,
              color: WoussonColors.textMuted,
              size: 22,
            ),
          ),
      ],
    );
  }
}

/// Abonnement et paiement.
///
/// VISIBLE SEULEMENT AVEC `billing.read`.
class BillingPanel extends ConsumerWidget {
  const BillingPanel({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final access = ref.watch(accessProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        PanelHeader(title: context.l10n.settingsTabBilling),

        // LE FRONTEND N'EST JAMAIS SOURCE DE VERITE D'UN ABONNEMENT.
        // `CLAUDE.md` l'interdit nommement : ce qui s'affiche ici sert a
        // LIRE, jamais a decider qu'une fonctionnalite s'ouvre.
        ReadOnlyField(label: context.l10n.billingState, value: null),

        // DEUX ECRANS, DEUX PUBLICS. `billing.pay` mene a l'abonnement de
        // SON organisation, avec de quoi le regler ; `billing.manage` a la
        // console Wousson, qui liste ceux de tous les clients. Les deux
        // permissions ne se croisent chez personne.
        if (access.can(Permissions.billingPay)) ...<Widget>[
          const SizedBox(height: WoussonSpacing.lg),
          WoussonButton.secondary(
            label: context.l10n.billingPay,
            icon: Icons.credit_card_outlined,
            onPressed: () => context.go('/subscription'),
          ),
        ],

        if (access.can(Permissions.billingManage)) ...<Widget>[
          const SizedBox(height: WoussonSpacing.lg),
          WoussonButton.secondary(
            label: context.l10n.billingSeeAll,
            icon: Icons.credit_card_outlined,
            onPressed: () => context.go('/subscriptions'),
          ),
        ],
      ],
    );
  }
}
