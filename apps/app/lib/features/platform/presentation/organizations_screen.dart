import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../app/theme/wousson_colors.dart';
import '../../../app/theme/wousson_theme.dart';
import '../../../core/permissions/roles.dart';
import '../../../shared/widgets/wousson_badge.dart';
import '../../../shared/widgets/wousson_button.dart';
import '../../../shared/widgets/wousson_card.dart';
import '../../../shared/widgets/wousson_empty_state.dart';
import '../../../shared/widgets/wousson_error_state.dart';
import '../../../shared/widgets/wousson_loader.dart';
import '../data/platform_repository.dart';
import '../domain/platform_organization.dart';
import 'create_farm_sheet.dart';
import 'provision_organization_sheet.dart';

final platformRepositoryProvider = Provider<PlatformRepository>((ref) {
  return SupabasePlatformRepository(ref.watch(supabaseClientProvider));
});

final platformOrganizationsProvider =
    FutureProvider<List<PlatformOrganization>>((ref) async {
      final context = await ref.watch(userContextProvider.future);
      if (!context.isPlatformAdmin) return const <PlatformOrganization>[];
      return ref.watch(platformRepositoryProvider).organizations();
    });

/// Console de l'equipe Wousson.
///
/// Ecran d'entree de l'administrateur plateforme : la liste des
/// organisations clientes, leurs fermes et leurs responsables.
///
/// Aucune donnee d'exploitation n'y figure, et ce n'est pas un oubli :
/// `platform_organizations()` n'en retourne aucune, et RLS refuserait de
/// toute facon si l'ecran en demandait.
class OrganizationsScreen extends ConsumerWidget {
  const OrganizationsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final organizationsAsync = ref.watch(platformOrganizationsProvider);

    return organizationsAsync.when(
      loading: () => const WoussonLoader(message: 'Chargement des clients'),
      error: (error, _) => WoussonErrorState(
        title: 'Organisations indisponibles',
        description: 'La liste des clients n a pas pu etre chargee.',
        details: '$error',
        onRetry: () => ref.invalidate(platformOrganizationsProvider),
      ),
      data: (organizations) {
        if (organizations.isEmpty) {
          return WoussonEmptyState(
            icon: Icons.apartment_outlined,
            title: 'Aucun client',
            description:
                'Ouvrez une premiere organisation cliente : sa ferme et son '
                'responsable seront crees avec elle.',
            actionLabel: 'Ouvrir un client',
            onAction: () => _openProvision(context),
          );
        }

        return RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(platformOrganizationsProvider);
            await ref.read(platformOrganizationsProvider.future);
          },
          child: ListView(
            padding: const EdgeInsets.all(WoussonSpacing.lg),
            children: <Widget>[
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      '${organizations.length} organisation'
                      '${organizations.length > 1 ? 's' : ''} cliente'
                      '${organizations.length > 1 ? 's' : ''}',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                  WoussonButton.primary(
                    label: 'Ouvrir un client',
                    icon: Icons.add_business_outlined,
                    onPressed: () => _openProvision(context),
                  ),
                ],
              ),
              const SizedBox(height: WoussonSpacing.lg),
              for (final organization in organizations) ...<Widget>[
                _OrganizationCard(organization: organization),
                const SizedBox(height: WoussonSpacing.md),
              ],
            ],
          ),
        );
      },
    );
  }

  void _openProvision(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => const ProvisionOrganizationSheet(),
    );
  }
}

class _OrganizationCard extends ConsumerWidget {
  const _OrganizationCard({required this.organization});

  final PlatformOrganization organization;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final farmCount = organization.farms.length;
    final memberCount = organization.members.length;

    return WoussonCard(
      title: organization.name,
      subtitle:
          '$farmCount ferme${farmCount > 1 ? 's' : ''} · '
          '$memberCount membre${memberCount > 1 ? 's' : ''}'
          '${organization.pendingInvitations > 0 ? ' · ${organization.pendingInvitations} invitation(s) en attente' : ''}',
      // Une organisation sans responsable actif ne peut plus evoluer :
      // personne n'y a le droit d'inviter. C'est le seul defaut structurel
      // que cette console doit crier.
      emphasis: organization.hasActiveManager
          ? WoussonCardEmphasis.neutral
          : WoussonCardEmphasis.alert,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (!organization.hasActiveManager)
            Padding(
              padding: const EdgeInsets.only(bottom: WoussonSpacing.sm),
              child: Row(
                children: <Widget>[
                  const Icon(
                    Icons.warning_amber_outlined,
                    size: 16,
                    color: WoussonColors.redAccent,
                  ),
                  const SizedBox(width: WoussonSpacing.xs),
                  Expanded(
                    child: Text(
                      'Aucun responsable actif. Personne ne peut inviter '
                      'dans cette organisation.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: WoussonColors.redAccent,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          if (organization.farms.isNotEmpty) ...<Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Text('Fermes', style: theme.textTheme.labelMedium),
                ),
                TextButton.icon(
                  onPressed: () => showModalBottomSheet<void>(
                    context: context,
                    isScrollControlled: true,
                    builder: (_) => CreateFarmSheet(
                      organizationId: organization.id,
                      organizationName: organization.name,
                    ),
                  ),
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('Ajouter'),
                ),
              ],
            ),
            const SizedBox(height: WoussonSpacing.xs),
            Wrap(
              spacing: WoussonSpacing.xs,
              runSpacing: WoussonSpacing.xs,
              children: <Widget>[
                for (final farm in organization.farms)
                  WoussonBadge(
                    label: farm.name,
                    icon: Icons.warehouse_outlined,
                    tone: farm.isActive
                        ? WoussonBadgeTone.neutral
                        : WoussonBadgeTone.pending,
                  ),
              ],
            ),
            const SizedBox(height: WoussonSpacing.md),
          ] else
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => showModalBottomSheet<void>(
                  context: context,
                  isScrollControlled: true,
                  builder: (_) => CreateFarmSheet(
                    organizationId: organization.id,
                    organizationName: organization.name,
                  ),
                ),
                icon: const Icon(Icons.add_business_outlined, size: 18),
                label: const Text('Ajouter la premiere ferme'),
              ),
            ),
          if (organization.members.isNotEmpty) ...<Widget>[
            Text('Membres', style: theme.textTheme.labelMedium),
            const SizedBox(height: WoussonSpacing.xs),
            for (final member in organization.members)
              Padding(
                padding: const EdgeInsets.only(bottom: WoussonSpacing.xs),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Text(
                            member.displayName,
                            style: theme.textTheme.bodyMedium,
                          ),
                          if (member.email != null)
                            Text(
                              member.email!,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: WoussonColors.blueLight,
                              ),
                            ),
                        ],
                      ),
                    ),
                    WoussonBadge(label: _roleLabel(member.role)),
                    const SizedBox(width: WoussonSpacing.xs),
                    WoussonBadge(
                      label: _statusLabel(member.status),
                      tone: member.status == MemberStatus.active
                          ? WoussonBadgeTone.positive
                          : WoussonBadgeTone.critical,
                    ),
                  ],
                ),
              ),
          ],
        ],
      ),
    );
  }
}

String _roleLabel(OrgRole? role) => switch (role) {
  OrgRole.farmManager => 'Responsable',
  OrgRole.farmOperator => 'Gestionnaire',
  OrgRole.fieldAgent => 'Agent terrain',
  null => 'Role inconnu',
};

String _statusLabel(MemberStatus? status) => switch (status) {
  MemberStatus.active => 'Actif',
  MemberStatus.invited => 'Invite',
  MemberStatus.suspended => 'Suspendu',
  MemberStatus.disabled => 'Desactive',
  null => 'Inconnu',
};
