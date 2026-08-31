import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/providers.dart';
import '../../../app/theme/wousson_colors.dart';
import '../../../app/theme/wousson_theme.dart';
import '../../../shared/widgets/wousson_card.dart';
import '../../../shared/widgets/wousson_empty_state.dart';
import '../../../shared/widgets/wousson_error_state.dart';
import '../../../shared/widgets/wousson_loader.dart';
import '../data/platform_repository.dart';
import '../domain/platform_organization.dart';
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

    return Scaffold(
      backgroundColor: Colors.transparent,
      // Le bouton d'action est en bas a droite, comme Collecte, Sortie ou
      // Mortalite : le geste principal d'un ecran est toujours au meme
      // endroit, quel que soit le role.
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openProvision(context),
        icon: const Icon(Icons.add),
        label: const Text('Organisation'),
      ),
      body: _body(context, ref, organizationsAsync),
    );
  }

  Widget _body(
    BuildContext context,
    WidgetRef ref,
    AsyncValue<List<PlatformOrganization>> organizationsAsync,
  ) {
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
          return const WoussonEmptyState(
            icon: Icons.apartment_outlined,
            title: 'Aucun client',
            description:
                'Ouvrez une premiere organisation cliente : sa ferme et son '
                'responsable seront crees avec elle.',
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
              Text(
                '${organizations.length} organisation'
                '${organizations.length > 1 ? 's' : ''} cliente'
                '${organizations.length > 1 ? 's' : ''}',
                style: Theme.of(context).textTheme.titleMedium,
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

/// Une organisation dans la liste : trois faits, et une porte.
///
/// TROIS FAITS, PAS L'INVENTAIRE. La carte listait les fermes ET les
/// membres : une organisation de trois fermes et huit personnes occupait un
/// ecran entier, et parcourir vingt clients devenait impossible. Le nom, le
/// nombre de fermes, le nombre de membres suffisent a reconnaitre un client
/// et a reperer une anomalie.
///
/// LE RESTE EST DERRIERE LA CARTE. Toucher ouvre la fiche : les fermes une
/// par une, le responsable, et les actions.
///
/// UNE SEULE ALERTE SURVIT A LA LISTE : l'absence de responsable actif.
/// Elle bloque l'organisation -- plus personne ne peut inviter -- et c'est
/// le seul defaut qui merite d'etre crie avant qu'on ouvre la fiche.
class _OrganizationCard extends StatelessWidget {
  const _OrganizationCard({required this.organization});

  final PlatformOrganization organization;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final farmCount = organization.farms.length;
    final memberCount = organization.members.length;

    return WoussonCard(
      title: organization.name,
      subtitle:
          '$farmCount ferme${farmCount > 1 ? 's' : ''}, '
          '$memberCount membre${memberCount > 1 ? 's' : ''}',
      emphasis: organization.hasActiveManager
          ? WoussonCardEmphasis.neutral
          : WoussonCardEmphasis.alert,
      onTap: () => context.go('/organizations/${organization.id}'),
      child: Row(
        children: <Widget>[
          Expanded(
            child: organization.hasActiveManager
                ? Text(
                    'Voir les fermes et le responsable',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: WoussonColors.blueLight,
                    ),
                  )
                : Row(
                    children: <Widget>[
                      const Icon(
                        Icons.warning_amber_outlined,
                        size: 16,
                        color: WoussonColors.redAccent,
                      ),
                      const SizedBox(width: WoussonSpacing.xs),
                      Expanded(
                        child: Text(
                          'Aucun responsable actif. Personne ne peut '
                          'inviter dans cette organisation.',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: WoussonColors.redAccent,
                          ),
                        ),
                      ),
                    ],
                  ),
          ),
          const Icon(Icons.chevron_right, color: WoussonColors.blueLight),
        ],
      ),
    );
  }
}
