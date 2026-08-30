import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../app/theme/wousson_colors.dart';
import '../../../app/theme/wousson_theme.dart';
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
      loading: () => const WoussonLoader(message: 'Chargement de votre equipe'),
      error: (error, _) => WoussonErrorState(
        title: 'Contexte indisponible',
        description:
            'Impossible de determiner votre organisation. Verifiez votre '
            'connexion et reessayez.',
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
                ? 'Votre compte administre la plateforme Wousson. Il n est '
                      'rattache a aucune organisation cliente, et n a donc '
                      'aucune equipe a afficher.'
                : 'Votre compte n est rattache a aucune organisation active. '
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
        description: 'La liste n a pas pu etre chargee.',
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
                ? 'Invitez vos collegues pour qu ils rejoignent '
                      '${organizationName ?? 'votre organisation'}.'
                : 'Votre organisation ne compte aucun membre actif.',
            actionLabel: canManage ? 'Inviter un membre' : null,
            onAction: canManage ? () => _openInvite(context) : null,
          );
        }

        // Cas 3 : la liste.
        return RefreshIndicator(
          onRefresh: () async {
            ref
              ..invalidate(organizationMembersProvider)
              ..invalidate(organizationInvitationsProvider);
            await ref.read(organizationMembersProvider.future);
          },
          child: ListView(
            padding: const EdgeInsets.all(WoussonSpacing.lg),
            children: <Widget>[
              _Header(
                organizationName: organizationName,
                memberCount: members.length,
                canManage: canManage,
                onInvite: () => _openInvite(context),
              ),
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
            ],
          ),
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

class _Header extends StatelessWidget {
  const _Header({
    required this.memberCount,
    required this.canManage,
    required this.onInvite,
    this.organizationName,
  });

  final String? organizationName;
  final int memberCount;
  final bool canManage;
  final VoidCallback onInvite;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: <Widget>[
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              if (organizationName != null)
                Text(
                  organizationName!,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              Text(
                '$memberCount membre${memberCount > 1 ? 's' : ''}',
                style: Theme.of(
                  context,
                ).textTheme.bodySmall?.copyWith(color: WoussonColors.blueLight),
              ),
            ],
          ),
        ),
        if (canManage)
          WoussonButton.primary(
            label: 'Inviter',
            icon: Icons.person_add_outlined,
            onPressed: onInvite,
          ),
      ],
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

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text('Invitations', style: Theme.of(context).textTheme.titleSmall),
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
                  '${roleLabel(invitation.role)} · expire le '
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
              tooltip: 'Revoquer',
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
