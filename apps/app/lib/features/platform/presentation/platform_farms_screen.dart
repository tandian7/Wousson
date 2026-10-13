import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/wousson_colors.dart';
import '../../../app/theme/wousson_theme.dart';
import '../../../core/i18n/l10n.dart';
import '../../../core/permissions/roles.dart';
import '../../../shared/widgets/wousson_badge.dart';
import '../../../shared/widgets/wousson_card.dart';
import '../../../shared/widgets/wousson_empty_state.dart';
import '../../../shared/widgets/wousson_error_state.dart';
import '../../../shared/widgets/wousson_icon.dart';
import '../../../shared/widgets/wousson_loader.dart';
import '../data/platform_repository.dart';
import '../domain/platform_organization.dart';
import 'organizations_screen.dart' show platformOrganizationsProvider;
import 'platform_screens.dart' show subscriptionsProvider;

/// Une ferme vue depuis la plateforme.
///
/// ASSEMBLEE ICI, PAS EN BASE. Trois lectures existantes se croisent :
/// l'organisation et ses fermes, ses membres, son abonnement. Ajouter une
/// vue PostgreSQL pour le faire fondrait des donnees de facturation dans
/// une lecture d'annuaire, et il faudrait la maintenir en plus des trois.
///
/// L'ETAT DE PAIEMENT EST CELUI DE L'ORGANISATION, pas de la ferme.
/// `subscriptions` porte `organization_id` : c'est l'organisation qui
/// souscrit, pas chacune de ses fermes. Deux fermes d'un meme client
/// partagent donc le meme etat, et la colonne le dit sans pretendre a une
/// finesse qui n'existe pas.
@immutable
class PlatformFarmRow {
  const PlatformFarmRow({
    required this.farm,
    required this.organizationId,
    required this.organizationName,
    required this.managers,
    this.subscriptionStatus,
  });

  final PlatformFarm farm;
  final String organizationId;
  final String organizationName;

  /// Les responsables de l'organisation. Il en faut au moins un : sans
  /// lui, personne ne peut inviter ni piloter.
  final List<PlatformMember> managers;

  /// `null` quand aucun abonnement n'existe encore.
  final String? subscriptionStatus;
}

/// Toutes les fermes de la plateforme, toutes organisations confondues.
final platformFarmsProvider = FutureProvider<List<PlatformFarmRow>>((
  ref,
) async {
  final organizations = await ref.watch(platformOrganizationsProvider.future);
  final subscriptions = await ref.watch(subscriptionsProvider.future);

  final byOrganization = <String, SubscriptionLine>{
    for (final line in subscriptions) line.organizationId: line,
  };

  return <PlatformFarmRow>[
    for (final organization in organizations)
      for (final farm in organization.farms)
        PlatformFarmRow(
          farm: farm,
          organizationId: organization.id,
          organizationName: organization.name,
          managers: organization.members
              .where((member) => member.role == OrgRole.farmManager)
              .toList(growable: false),
          subscriptionStatus: byOrganization[organization.id]?.status,
        ),
  ];
});

/// Annuaire des fermes de la plateforme.
///
/// CE N'EST PAS `/farms`. L'ecran du responsable client montre SES fermes,
/// celles de son perimetre. Celui-ci les montre TOUTES, avec ce que
/// l'equipe Wousson a besoin de savoir : a qui la ferme appartient, qui la
/// pilote, et si le client paie.
///
/// AUCUNE DONNEE D'EXPLOITATION. Ni effectif, ni ponte, ni chiffres :
/// l'ADR-004 refuse a l'equipe plateforme l'acces RLS aux donnees metier,
/// et cet ecran n'essaie pas de le contourner. Il liste des fermes, pas ce
/// qui s'y passe.
class PlatformFarmsScreen extends ConsumerWidget {
  const PlatformFarmsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final farms = ref.watch(platformFarmsProvider);

    return farms.when(
      loading: () => WoussonLoader(message: context.l10n.platFarmsLoading),
      error: (error, _) => WoussonErrorState(
        title: context.l10n.platFarmsUnavailableTitle,
        description: context.l10n.platListUnavailable,
        details: '$error',
        onRetry: () => ref.invalidate(platformFarmsProvider),
      ),
      data: (rows) {
        if (rows.isEmpty) {
          return WoussonEmptyState(
            glyph: WoussonGlyph.fermes,
            title: context.l10n.platNoFarmTitle,
            description: context.l10n.platNoFarmYet,
          );
        }

        return RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(platformFarmsProvider);
            await ref.read(platformFarmsProvider.future);
          },
          child: ListView(
            padding: const EdgeInsets.all(WoussonSpacing.lg),
            children: <Widget>[
              Text(
                rows.length > 1
                    ? context.l10n.platFarmsOnPlatformMany(rows.length)
                    : context.l10n.platFarmsOnPlatformOne,
                style: Theme.of(
                  context,
                ).textTheme.bodySmall?.copyWith(color: WoussonColors.textMuted),
              ),
              const SizedBox(height: WoussonSpacing.md),
              for (final row in rows) ...<Widget>[
                _FarmRow(row: row),
                const SizedBox(height: WoussonSpacing.md),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _FarmRow extends StatelessWidget {
  const _FarmRow({required this.row});

  final PlatformFarmRow row;

  @override
  Widget build(BuildContext context) {
    return WoussonCard(
      title: row.farm.name,
      subtitle: row.organizationName,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          _Field(
            label: context.l10n.platSupervisor,
            // SANS RESPONSABLE, L'ORGANISATION EST BLOQUEE : personne ne
            // peut inviter ni piloter. C'est la premiere anomalie que
            // l'equipe plateforme doit voir.
            value: row.managers.isEmpty
                ? null
                : row.managers
                      .map((m) => m.displayNameIn(context.l10n))
                      .join(', '),
            missing: context.l10n.platNoSupervisor,
          ),
          _Field(
            label: context.l10n.platPayment,
            value: row.subscriptionStatus == null
                ? null
                : _statusLabel(row.subscriptionStatus!, context.l10n),
            missing: context.l10n.platNoSubscription,
          ),
          const SizedBox(height: WoussonSpacing.xs),
          Row(
            children: <Widget>[
              WoussonBadge(
                label: row.farm.isActive
                    ? context.l10n.platFarmActiveLong
                    : context.l10n.platFarmClosedLong,
                tone: row.farm.isActive
                    ? WoussonBadgeTone.positive
                    : WoussonBadgeTone.pending,
              ),
              const SizedBox(width: WoussonSpacing.sm),
              if (row.subscriptionStatus != null)
                WoussonBadge(
                  label: _statusLabel(row.subscriptionStatus!, context.l10n),
                  tone: _statusTone(row.subscriptionStatus!),
                ),
            ],
          ),
        ],
      ),
    );
  }

  static String _statusLabel(String status, AppLocalizations l) =>
      switch (status) {
        'active' => l.platSubUpToDate,
        'trialing' => l.platSubTrial,
        'past_due' => l.platSubLate,
        'cancelled' || 'canceled' => l.platSubCancelled,
        final other => other,
      };

  static WoussonBadgeTone _statusTone(String status) => switch (status) {
    'active' => WoussonBadgeTone.positive,
    'trialing' => WoussonBadgeTone.pending,
    'past_due' => WoussonBadgeTone.critical,
    _ => WoussonBadgeTone.neutral,
  };
}

class _Field extends StatelessWidget {
  const _Field({
    required this.label,
    required this.value,
    required this.missing,
  });

  final String label;
  final String? value;

  /// Ce qu'on ecrit quand la valeur manque, et c'est une INFORMATION,
  /// pas un tiret : « aucun responsable » est une anomalie a traiter.
  final String missing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final filled = value != null && value!.isNotEmpty;

    return Padding(
      padding: const EdgeInsets.only(bottom: WoussonSpacing.xs),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          SizedBox(
            width: 110,
            child: Text(
              label,
              style: theme.textTheme.bodySmall?.copyWith(
                color: WoussonColors.textMuted,
              ),
            ),
          ),
          Expanded(
            child: Text(
              filled ? value! : missing,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: filled
                    ? WoussonColors.bluePrimary
                    : WoussonColors.redAccent,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
