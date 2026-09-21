import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../app/theme/wousson_colors.dart';
import '../../../app/theme/wousson_theme.dart';
import '../../../core/errors/user_message.dart';
import '../../../core/permissions/permissions.dart';
import '../../../core/permissions/roles.dart';
import '../../../shared/widgets/wousson_badge.dart';
import '../../../shared/widgets/wousson_button.dart';
import '../../../shared/widgets/wousson_card.dart';
import '../../../shared/widgets/wousson_empty_state.dart';
import '../../../shared/widgets/wousson_error_state.dart';
import '../../../shared/widgets/wousson_loader.dart';
import '../domain/invitation.dart';
import '../domain/organization_member.dart';
import 'invite_member_sheet.dart';
import 'manage_member_sheet.dart';
import 'member_labels.dart';
import 'users_providers.dart';

/// Page Utilisateurs.
///
/// Trois situations, trois messages differents. Les confondre serait un
/// mensonge : dire « aucun utilisateur » a quelqu'un qui n'appartient a
/// aucune organisation lui laisse croire que son organisation est vide.
class UsersScreen extends ConsumerWidget {
  const UsersScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final contextAsync = ref.watch(userContextProvider);

    return contextAsync.when(
      loading: () => const WoussonLoader(message: 'Chargement de votre équipe'),
      error: (error, _) => WoussonErrorState(
        title: 'Contexte indisponible',
        description:
            'Impossible de déterminer votre organisation. Vérifiez votre '
            'connexion et réessayez.',
        details: '$error',
        onRetry: () => ref.invalidate(userContextProvider),
      ),
      data: (userContext) {
        // Cas 1 : session valide, aucune organisation. Concerne l'equipe
        // plateforme, un compte suspendu, ou un compte jamais rattache.
        if (!userContext.isOrganizationMember) {
          return WoussonEmptyState(
            icon: Icons.apartment_outlined,
            title: 'Aucune organisation',
            description: userContext.isPlatformAdmin
                ? 'Votre compte administre la plateforme Wousson. Il n’est '
                      'rattaché à aucune organisation cliente, et n’a donc '
                      'aucune équipe à afficher.'
                : 'Votre compte n’est rattaché à aucune organisation active. '
                      'Contactez le responsable de votre ferme.',
          );
        }

        return _MembersView(organizationName: userContext.organizationName);
      },
    );
  }
}

class _MembersView extends ConsumerWidget {
  const _MembersView({this.organizationName});

  final String? organizationName;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final access = ref.watch(accessProvider);
    final membersAsync = ref.watch(organizationMembersProvider);
    final canManage = access.can(Permissions.usersManage);

    return membersAsync.when(
      loading: () => const WoussonLoader(message: 'Chargement des membres'),
      error: (error, _) => WoussonErrorState(
        title: 'Membres indisponibles',
        description: 'La liste n’a pas pu être chargée.',
        details: '$error',
        onRetry: () => ref.invalidate(organizationMembersProvider),
      ),
      data: (members) {
        // Cas 2 : organisation reelle, mais aucun membre.
        if (members.isEmpty) {
          return WoussonEmptyState(
            icon: Icons.group_outlined,
            title: 'Aucun membre',
            description: canManage
                ? 'Invitez vos collègues pour qu’ils rejoignent '
                      '${organizationName ?? 'votre organisation'}.'
                : 'Votre organisation ne compte aucun membre actif.',
            actionLabel: canManage ? 'Inviter un membre' : null,
            onAction: canManage ? () => _openInvite(context) : null,
          );
        }

        // Cas 3 : la liste.
        return Scaffold(
          body: RefreshIndicator(
            onRefresh: () async {
              ref
                ..invalidate(organizationMembersProvider)
                ..invalidate(organizationInvitationsProvider);
              await ref.read(organizationMembersProvider.future);
            },
            child: ListView(
              padding: const EdgeInsets.all(WoussonSpacing.lg),
              children: <Widget>[
                _Header(memberCount: members.length),
                const SizedBox(height: WoussonSpacing.lg),
                for (final member in members) ...<Widget>[
                  _MemberCard(
                    member: member,
                    canManage: canManage,
                    isSelf:
                        member.userId ==
                        ref.read(userContextProvider).value?.userId,
                    activeManagerCount: members
                        .where(
                          (item) =>
                              item.role == OrgRole.farmManager && item.isActive,
                        )
                        .length,
                  ),
                  const SizedBox(height: WoussonSpacing.sm),
                ],
                if (canManage) ...<Widget>[
                  const SizedBox(height: WoussonSpacing.lg),
                  const _InvitationsSection(),
                ],

                // Le bouton flottant recouvre la fin de la liste. Sans cet
                // espace, la derniere invitation serait illisible.
                const SizedBox(height: WoussonSpacing.xxl * 2),
              ],
            ),
          ),
          // MEME GESTE QUE « COLLECTE » ET « SORTIE » : l'action principale
          // d'un ecran vit en bas a droite, au pouce. Elle etait ici en
          // haut, a cote du titre -- une place differente pour un geste de
          // meme nature, et l'utilisateur devait la chercher.
          floatingActionButton: canManage
              ? FloatingActionButton.extended(
                  onPressed: () => _openInvite(context),
                  icon: const Icon(Icons.person_add_outlined),
                  label: const Text('Inviter'),
                )
              : null,
        );
      },
    );
  }

  void _openInvite(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => const InviteMemberSheet(),
    );
  }
}

/// Combien de membres, et rien d'autre.
///
/// LE NOM DE L'ORGANISATION A ETE RETIRE. Il figure deja dans la barre
/// haute, avec le selecteur de ferme : le repeter en tete de liste occupait
/// une ligne pour redire ce que l'utilisateur venait de lire.
class _Header extends StatelessWidget {
  const _Header({required this.memberCount});

  final int memberCount;

  @override
  Widget build(BuildContext context) {
    return Text(
      '$memberCount membre${memberCount > 1 ? 's' : ''}',
      style: Theme.of(
        context,
      ).textTheme.bodySmall?.copyWith(color: WoussonColors.blueLight),
    );
  }
}

class _MemberCard extends StatelessWidget {
  const _MemberCard({
    required this.member,
    required this.canManage,
    required this.isSelf,
    required this.activeManagerCount,
  });

  final OrganizationMember member;
  final bool canManage;
  final bool isSelf;
  final int activeManagerCount;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return WoussonCard(
      onTap: canManage
          ? () => showModalBottomSheet<void>(
              context: context,
              isScrollControlled: true,
              builder: (_) => ManageMemberSheet(
                member: member,
                isSelf: isSelf,
                activeManagerCount: activeManagerCount,
              ),
            )
          : null,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          CircleAvatar(
            backgroundColor: WoussonColors.blueLightest,
            child: Text(
              member.displayName.characters.first.toUpperCase(),
              style: const TextStyle(
                color: WoussonColors.bluePrimary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(width: WoussonSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(member.displayName, style: theme.textTheme.titleSmall),
                if (member.email != null)
                  Text(
                    member.email!,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: WoussonColors.blueLight,
                    ),
                  ),
                const SizedBox(height: WoussonSpacing.xs),
                Text(
                  'Membre depuis le ${_formatDate(member.joinedAt)}',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: WoussonColors.blueLight,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: WoussonSpacing.sm),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              WoussonBadge(label: roleLabel(member.role)),
              const SizedBox(height: WoussonSpacing.xs),
              WoussonBadge(
                label: statusLabel(member.status),
                tone: member.isActive
                    ? WoussonBadgeTone.positive
                    : WoussonBadgeTone.critical,
              ),
            ],
          ),
          if (canManage) ...<Widget>[
            const SizedBox(width: WoussonSpacing.xs),
            const Icon(
              Icons.chevron_right,
              size: 20,
              color: WoussonColors.blueLight,
            ),
          ],
        ],
      ),
    );
  }
}

class _InvitationsSection extends ConsumerWidget {
  const _InvitationsSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final invitationsAsync = ref.watch(organizationInvitationsProvider);

    return invitationsAsync.when(
      loading: () => const Padding(
        padding: EdgeInsets.all(WoussonSpacing.md),
        child: Center(child: WoussonLoader.inline()),
      ),
      error: (_, _) => const SizedBox.shrink(),
      data: (invitations) {
        if (invitations.isEmpty) return const SizedBox.shrink();
        final now = DateTime.now();

        // UNE INVITATION CLOSE N'A PLUS D'EFFET. Revoquee ou expiree, elle
        // ne peut plus etre acceptee : la garder n'apporte rien, et la
        // liste finit par contenir plus de tentatives mortes que de
        // membres.
        final closed = invitations
            .where(
              (invitation) =>
                  invitation.status == InvitationStatus.revoked ||
                  invitation.status == InvitationStatus.expired,
            )
            .length;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    'Invitations',
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                ),
                // Rien a purger, pas de bouton : un bouton qui ne fait
                // rien vaut moins que son absence.
                if (closed > 0 &&
                    ref.watch(accessProvider).can(Permissions.usersManage))
                  _PurgeButton(count: closed),
              ],
            ),
            const SizedBox(height: WoussonSpacing.sm),
            for (final invitation in invitations) ...<Widget>[
              _InvitationCard(invitation: invitation, now: now),
              const SizedBox(height: WoussonSpacing.sm),
            ],
          ],
        );
      },
    );
  }
}

/// Efface les invitations revoquees ou expirees.
///
/// LES ACCEPTEES RESTENT. Elles disent comment un membre est entre : c'est
/// la meme exigence de tracabilite que partout ailleurs, et c'est le
/// serveur qui la tient, pas ce bouton.
class _PurgeButton extends ConsumerStatefulWidget {
  const _PurgeButton({required this.count});

  /// Nombre d'invitations closes, tel que l'ecran le voit. Sert au
  /// libelle ; le decompte qui fait foi est celui que renvoie le serveur.
  final int count;

  @override
  ConsumerState<_PurgeButton> createState() => _PurgeButtonState();
}

class _PurgeButtonState extends ConsumerState<_PurgeButton> {
  bool _busy = false;

  Future<void> _purge() async {
    setState(() => _busy = true);
    final messenger = ScaffoldMessenger.maybeOf(context);

    try {
      final removed = await ref
          .read(usersRepositoryProvider)
          .purgeClosedInvitations();
      ref.invalidate(organizationInvitationsProvider);

      messenger?.showSnackBar(
        SnackBar(
          content: Text(
            removed == 0
                ? 'Aucune invitation à effacer.'
                : '$removed invitation${removed > 1 ? 's' : ''} effacée'
                      '${removed > 1 ? 's' : ''}.',
          ),
        ),
      );
    } on Object catch (error) {
      messenger?.showSnackBar(
        SnackBar(
          content: Text(
            describeFailure(error, action: 'La purge a échoué.').message,
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return WoussonButton.secondary(
      label: 'Effacer les ${widget.count} closes',
      icon: Icons.delete_sweep_outlined,
      loading: _busy,
      onPressed: _busy ? null : _purge,
    );
  }
}

class _InvitationCard extends ConsumerWidget {
  const _InvitationCard({required this.invitation, required this.now});

  final Invitation invitation;
  final DateTime now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pending = invitation.canBeRevokedAt(now);

    return WoussonCard(
      emphasis: WoussonCardEmphasis.neutral,
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  invitation.email,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                Text(
                  '${roleLabel(invitation.role)}, expire le '
                  '${_formatDate(invitation.expiresAt)}',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: WoussonColors.blueLight,
                  ),
                ),
              ],
            ),
          ),
          WoussonBadge(
            label: invitation.labelAt(now),
            tone: pending ? WoussonBadgeTone.pending : WoussonBadgeTone.neutral,
          ),
          if (pending)
            IconButton(
              icon: const Icon(Icons.cancel_outlined, size: 20),
              tooltip: 'Révoquer',
              color: WoussonColors.redAccent,
              onPressed: () async {
                await ref
                    .read(usersRepositoryProvider)
                    .revokeInvitation(invitation.id);
                ref.invalidate(organizationInvitationsProvider);
              },
            ),
        ],
      ),
    );
  }
}

String _formatDate(DateTime date) {
  final local = date.toLocal();
  return '${local.day.toString().padLeft(2, '0')}/'
      '${local.month.toString().padLeft(2, '0')}/${local.year}';
}
