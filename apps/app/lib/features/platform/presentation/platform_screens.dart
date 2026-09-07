import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/wousson_colors.dart';
import '../../../app/theme/wousson_theme.dart';
import '../../../shared/widgets/wousson_badge.dart';
import '../../../shared/widgets/wousson_card.dart';
import '../../../shared/widgets/wousson_empty_state.dart';
import '../../../shared/widgets/wousson_error_state.dart';
import '../../../shared/widgets/wousson_loader.dart';
import '../../../shared/widgets/wousson_notification.dart';
import '../../insights/presentation/metric_widgets.dart' show formatAmount;
import '../data/platform_repository.dart';
import 'organizations_screen.dart' show platformRepositoryProvider;

final subscriptionsProvider = FutureProvider<List<SubscriptionLine>>((ref) {
  return ref.watch(platformRepositoryProvider).subscriptions();
});

final _auditProvider = FutureProvider<List<AuditEntry>>((ref) {
  return ref.watch(platformRepositoryProvider).auditTrail();
});

/// Abonnements des organisations clientes.
///
/// LECTURE SEULE, ET CE N'EST PAS UNE ETAPE MANQUANTE. `subscriptions`
/// n'a aucune policy d'ecriture, par conception : un abonnement change
/// parce qu'un paiement a eu lieu, jamais parce que quelqu'un a touche un
/// bouton. Ce sont les webhooks de l'encaisseur qui l'ecrivent, avec la
/// cle serveur, hors de portee du client.
///
/// L'ECRAN N'OUVRE AUCUN DROIT. `CLAUDE.md` interdit de traiter le
/// frontend comme source de verite d'un abonnement : ce qui est affiche
/// ici sert a savoir ou en est un client, jamais a decider qu'une
/// fonctionnalite s'ouvre.
///
/// LA CHAINE D'ENCAISSEMENT EXISTE DESORMAIS (ADR-019) : le client ouvre
/// une intention depuis `/subscription`, et un webhook signe prolonge sa
/// periode. Cet ecran-ci n'en devient pas ecrivant pour autant --
/// `set_subscription` reste le chemin de l'equipe Wousson, pour un
/// reglement recu autrement qu'a travers un rail branche.
class SubscriptionsScreen extends ConsumerWidget {
  const SubscriptionsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final subscriptions = ref.watch(subscriptionsProvider);

    return subscriptions.when(
      loading: () => const WoussonLoader(message: 'Chargement des abonnements'),
      error: (error, _) => WoussonErrorState(
        title: 'Abonnements indisponibles',
        description:
            'La liste n a pas pu etre lue. Verifiez votre connexion, puis '
            'reessayez.',
        details: '$error',
        onRetry: () => ref.invalidate(subscriptionsProvider),
      ),
      data: (list) {
        if (list.isEmpty) {
          return const WoussonEmptyState(
            icon: Icons.credit_card_outlined,
            title: 'Aucun abonnement',
            description:
                'Aucune organisation cliente n a encore d abonnement '
                'enregistre.',
          );
        }

        return RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(subscriptionsProvider);
            await ref.read(subscriptionsProvider.future);
          },
          child: ListView(
            padding: const EdgeInsets.all(WoussonSpacing.lg),
            children: <Widget>[
              const WoussonNotification(
                message:
                    'Lecture seule. Un abonnement change quand un paiement '
                    'aboutit, jamais depuis cet ecran.',
              ),
              const SizedBox(height: WoussonSpacing.lg),
              for (final line in list) ...<Widget>[
                _SubscriptionCard(line: line),
                const SizedBox(height: WoussonSpacing.md),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _SubscriptionCard extends StatelessWidget {
  const _SubscriptionCard({required this.line});

  final SubscriptionLine line;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final trialing =
        line.trialEndsAt != null && line.trialEndsAt!.isAfter(DateTime.now());

    return WoussonCard(
      title: line.organizationName ?? 'Organisation sans nom',
      subtitle: line.planName,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Row(
            children: <Widget>[
              WoussonBadge(
                label: _statusLabel(line.status),
                tone: _statusTone(line.status),
              ),
              if (trialing) ...<Widget>[
                const SizedBox(width: WoussonSpacing.sm),
                const WoussonBadge(
                  label: 'Essai',
                  tone: WoussonBadgeTone.pending,
                ),
              ],
              const Spacer(),
              if (line.priceAmount != null && line.currency != null)
                Text(
                  formatAmount(line.priceAmount!, line.currency!),
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: WoussonColors.bluePrimary,
                  ),
                ),
            ],
          ),
          if (line.periodEnd != null) ...<Widget>[
            const SizedBox(height: WoussonSpacing.xs),
            Text(
              'Periode en cours jusqu au ${_date(line.periodEnd!)}',
              style: theme.textTheme.bodySmall?.copyWith(
                color: WoussonColors.blueLight,
              ),
            ),
          ],
        ],
      ),
    );
  }

  static String _statusLabel(String status) => switch (status) {
    'active' => 'Actif',
    'trialing' => 'Periode d essai',
    'past_due' => 'Impaye',
    'cancelled' || 'canceled' => 'Resilie',
    final other => other,
  };

  static WoussonBadgeTone _statusTone(String status) => switch (status) {
    'active' => WoussonBadgeTone.positive,
    'trialing' => WoussonBadgeTone.pending,
    'past_due' => WoussonBadgeTone.critical,
    _ => WoussonBadgeTone.neutral,
  };

  static String _date(DateTime value) =>
      '${value.day.toString().padLeft(2, '0')}/'
      '${value.month.toString().padLeft(2, '0')}/${value.year}';
}

/// Support : ce qui a ete ecrit, et par qui.
///
/// L'INTERVENTION DE SUPPORT SE DISTINGUE D'UNE SAISIE DE FERME. C'est
/// tout l'objet de l'[ADR-004] : l'equipe plateforme n'a aucun acces RLS
/// aux donnees metier, et ce qu'elle fait doit rester reperable. La
/// colonne `is_platform_actor` le dit, et cet ecran la met en avant plutot
/// que de la noyer dans une liste.
///
/// AUCUNE DONNEE METIER ICI. On lit l'action et le type d'objet -- « une
/// vente a ete creee » -- jamais son contenu. Le journal dit QUE quelque
/// chose s'est passe, pas COMBIEN.
///
/// TODO(PRODUCTION): le filtre par organisation et par periode. Cent
/// dernieres lignes suffisent pour un incident recent ; elles ne
/// suffiront pas pour une enquete.
class SupportScreen extends ConsumerWidget {
  const SupportScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final entries = ref.watch(_auditProvider);

    return entries.when(
      loading: () => const WoussonLoader(message: 'Chargement du journal'),
      error: (error, _) => WoussonErrorState(
        title: 'Journal indisponible',
        description:
            'Le journal d audit n a pas pu etre lu. Verifiez votre '
            'connexion, puis reessayez.',
        details: '$error',
        onRetry: () => ref.invalidate(_auditProvider),
      ),
      data: (list) {
        if (list.isEmpty) {
          return const WoussonEmptyState(
            icon: Icons.support_agent_outlined,
            title: 'Journal vide',
            description: 'Aucune ecriture tracee pour le moment.',
          );
        }

        return RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(_auditProvider);
            await ref.read(_auditProvider.future);
          },
          child: ListView(
            padding: const EdgeInsets.all(WoussonSpacing.lg),
            children: <Widget>[
              WoussonCard(
                title: 'Journal d audit',
                subtitle: '${list.length} dernieres ecritures',
                child: Column(
                  children: <Widget>[
                    for (final entry in list) _AuditRow(entry: entry),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _AuditRow extends StatelessWidget {
  const _AuditRow({required this.entry});

  final AuditEntry entry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.only(bottom: WoussonSpacing.sm),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          SizedBox(
            width: 96,
            child: Text(
              '${entry.occurredAt.day.toString().padLeft(2, '0')}/'
              '${entry.occurredAt.month.toString().padLeft(2, '0')} '
              '${entry.occurredAt.hour.toString().padLeft(2, '0')}h'
              '${entry.occurredAt.minute.toString().padLeft(2, '0')}',
              style: theme.textTheme.bodySmall?.copyWith(
                color: WoussonColors.blueLight,
              ),
            ),
          ),
          Expanded(
            child: Text(
              '${entry.action} ${entry.entityType}',
              style: theme.textTheme.bodyMedium,
            ),
          ),
          // L'intervention de Wousson se voit. C'est la seule chose que ce
          // journal doit rendre evidente.
          if (entry.isPlatformActor)
            const WoussonBadge(
              label: 'Wousson',
              tone: WoussonBadgeTone.critical,
            )
          else if (entry.actorRole != null)
            Text(
              entry.actorRole!,
              style: theme.textTheme.bodySmall?.copyWith(
                color: WoussonColors.blueLight,
              ),
            ),
        ],
      ),
    );
  }
}
