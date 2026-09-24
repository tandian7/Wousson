import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../app/theme/wousson_colors.dart';
import '../../../app/theme/wousson_theme.dart';
import '../../../core/errors/user_message.dart';
import '../../../core/i18n/l10n.dart';
import '../../../core/permissions/roles.dart';
import '../../../shared/widgets/wousson_button.dart';
import '../../../shared/widgets/wousson_notification.dart';
import '../domain/organization_member.dart';
import 'duty_picker.dart';
import 'member_labels.dart';
import 'users_providers.dart';

/// Gestion d'un membre : role, blocs de gestes, statut, fermes.
///
/// DESACTIVER, OU RETIRER. Deux gestes, du plus leger au plus lourd.
///
/// Desactiver garde le membre dans la liste, marque comme tel : il perd
/// tout acces immediatement, RLS ne le reconnait plus comme membre actif,
/// et un clic le reactive. C'est le geste courant.
///
/// Retirer le fait sortir de l'organisation ; il faudra une nouvelle
/// invitation pour revenir. AUCUN COMPTE N'EST SUPPRIME pour autant : seule
/// l'appartenance part, `profiles` reste, et « collecte saisie par Mamadou »
/// demeure lisible. C'est ce qui rend ce retrait acceptable la ou une
/// suppression de compte ne le serait pas.
///
/// DEUX GARDE-FOUS VIENNENT DU SERVEUR, pas de cet ecran :
///
///   * `app.guard_member_self_demotion` empeche de reduire son propre
///     acces, sans quoi un responsable pourrait se verrouiller dehors ;
///   * `app.guard_last_active_manager` empeche de retirer le dernier
///     responsable actif, une organisation sans responsable ne pourrait
///     plus jamais inviter personne.
///
/// L'ecran masque ces actions quand il les sait vaines, mais c'est
/// PostgreSQL qui refuse. Masquer un bouton n'est pas une securite.
class ManageMemberSheet extends ConsumerStatefulWidget {
  const ManageMemberSheet({
    required this.member,
    required this.isSelf,
    required this.activeManagerCount,
    super.key,
  });

  final OrganizationMember member;

  /// L'utilisateur se gere-t-il lui-meme ?
  final bool isSelf;

  /// Nombre de responsables actifs, ce membre compris.
  final int activeManagerCount;

  @override
  ConsumerState<ManageMemberSheet> createState() => _ManageMemberSheetState();
}

class _ManageMemberSheetState extends ConsumerState<ManageMemberSheet> {
  bool _busy = false;
  String? _error;

  /// Retirer ce membre laisserait-il l'organisation sans responsable ?
  bool get _isLastManager =>
      widget.member.role == OrgRole.farmManager &&
      widget.member.isActive &&
      widget.activeManagerCount <= 1;

  Future<void> _run(Future<void> Function() action) async {
    setState(() {
      _busy = true;
      _error = null;
    });

    try {
      await action();
      ref
        ..invalidate(organizationMembersProvider)
        ..invalidate(farmAssignmentsProvider)
        // Le perimetre de l'utilisateur courant peut avoir change : c'est
        // le cas quand on modifie son propre rattachement.
        ..invalidate(serverUserContextProvider);

      if (!mounted) return;
      Navigator.of(context).pop();
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = _explain(error);
      });
    }
  }

  /// Retire ce membre de l'organisation, apres confirmation.
  ///
  /// DEUX GESTES A NE PAS CONFONDRE. Desactiver garde le membre dans la
  /// liste, marque comme tel, et se defait d'un clic. Retirer le fait
  /// sortir : il faudra une nouvelle invitation pour revenir.
  ///
  /// SES SAISIES GARDENT SON NOM dans les deux cas. C'est ce qui rend ce
  /// retrait acceptable la ou une suppression de compte ne le serait pas :
  /// seule l'appartenance part, le profil reste.
  Future<void> _confirmRemoval(String name) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(context.l10n.mbrRemoveQuestion),
        content: Text(context.l10n.mbrRemoveExplanation(name)),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(context.l10n.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(context.l10n.mbrRemove),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    await _run(
      () =>
          ref.read(usersRepositoryProvider).removeMember(widget.member.userId),
    );
  }

  /// Traduit un refus du serveur en phrase utile.
  ///
  /// Les deux declencheurs levent avec un message explicite ; le reste
  /// passe par la couche commune, qui garde la phrase du serveur quand
  /// c'est lui qui l'a ecrite pour l'utilisateur.
  String _explain(Object error) {
    final text = '$error';
    if (text.contains('dernier responsable')) {
      return context.l10n.mbrLastSupervisor;
    }
    if (text.contains('propre')) {
      return context.l10n.mbrOwnAccess;
    }
    return describeFailure(
      error,
      action: context.l10n.mbrChangeFailedAction,
    ).message;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final member = widget.member;
    final repository = ref.read(usersRepositoryProvider);

    return Padding(
      padding: EdgeInsets.only(
        left: WoussonSpacing.lg,
        right: WoussonSpacing.lg,
        top: WoussonSpacing.lg,
        bottom: MediaQuery.viewInsetsOf(context).bottom + WoussonSpacing.lg,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(
              member.displayNameIn(context.l10n),
              style: theme.textTheme.titleMedium,
            ),
            if (member.email != null)
              Text(
                member.email!,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: WoussonColors.blueLight,
                ),
              ),
            const SizedBox(height: WoussonSpacing.lg),

            Text(
              context.l10n.invRole,
              style: theme.textTheme.labelSmall?.copyWith(
                color: WoussonColors.blueLight,
              ),
            ),
            const SizedBox(height: WoussonSpacing.sm),
            Wrap(
              spacing: WoussonSpacing.sm,
              runSpacing: WoussonSpacing.sm,
              children: <Widget>[
                for (final role in OrgRole.values)
                  ChoiceChip(
                    label: Text(roleLabel(role, context.l10n)),
                    selected: member.role == role,
                    // On ne propose pas de se retrograder soi-meme, ni de
                    // retirer le dernier responsable : le serveur
                    // refuserait, et un bouton qui mene a une erreur est
                    // pire qu'un bouton absent.
                    onSelected:
                        _busy ||
                            member.role == role ||
                            (widget.isSelf && role != OrgRole.farmManager) ||
                            (_isLastManager && role != OrgRole.farmManager)
                        ? null
                        : (_) => _run(
                            () => repository.changeRole(
                              userId: member.userId,
                              role: role,
                            ),
                          ),
                  ),
              ],
            ),

            if (widget.isSelf) ...<Widget>[
              const SizedBox(height: WoussonSpacing.sm),
              Text(
                context.l10n.mbrOwnAccessShort,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: WoussonColors.blueLight,
                ),
              ),
            ] else if (_isLastManager) ...<Widget>[
              const SizedBox(height: WoussonSpacing.sm),
              Text(
                context.l10n.mbrLastSupervisorRole,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: WoussonColors.blueLight,
                ),
              ),
            ],

            // LE RESPONSABLE S'ATTRIBUE AUSSI LES SIENS : l'eleveur qui
            // travaille seul coche la collecte pour lui-meme (ADR-027).
            const SizedBox(height: WoussonSpacing.lg),
            DutyPicker(
              selected: member.duties,
              onChanged: _busy
                  ? null
                  : (duties) => _run(
                      () => repository.setDuties(
                        userId: member.userId,
                        duties: duties,
                      ),
                    ),
            ),

            const SizedBox(height: WoussonSpacing.lg),
            _FarmAssignment(member: member, busy: _busy, onRun: _run),

            if (_error != null) ...<Widget>[
              const SizedBox(height: WoussonSpacing.md),
              WoussonNotification.error(
                message: _error!,
                onDismiss: () => setState(() => _error = null),
              ),
            ],

            const SizedBox(height: WoussonSpacing.xl),

            // DEUX GESTES, DU PLUS LEGER AU PLUS LOURD. Desactiver garde
            // le membre dans la liste et se defait ; retirer le fait
            // sortir de l'organisation.
            //
            // Les memes gardes que le serveur : ni soi-meme, ni le dernier
            // responsable actif. L'ecran double le controle, il ne le
            // remplace pas.
            if (!widget.isSelf && !_isLastManager) ...<Widget>[
              WoussonButton.secondary(
                label: member.isActive
                    ? context.l10n.mbrDeactivate
                    : context.l10n.mbrReactivate,
                icon: member.isActive ? Icons.block : Icons.check,
                expanded: true,
                loading: _busy,
                onPressed: _busy
                    ? null
                    : () => _run(
                        () => repository.changeStatus(
                          userId: member.userId,
                          status: member.isActive
                              ? MemberStatus.suspended
                              : MemberStatus.active,
                        ),
                      ),
              ),
              const SizedBox(height: WoussonSpacing.md),
              const Divider(height: 1, color: WoussonColors.blueLight2),
              const SizedBox(height: WoussonSpacing.md),
              WoussonButton.action(
                label: context.l10n.mbrRemoveFromOrg,
                icon: Icons.person_remove_outlined,
                expanded: true,
                loading: _busy,
                onPressed: _busy
                    ? null
                    : () => _confirmRemoval(
                        member.fullName ??
                            member.email ??
                            context.l10n.mbrThisMember,
                      ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Fermes auxquelles ce membre est rattache.
class _FarmAssignment extends ConsumerWidget {
  const _FarmAssignment({
    required this.member,
    required this.busy,
    required this.onRun,
  });

  final OrganizationMember member;
  final bool busy;
  final Future<void> Function(Future<void> Function()) onRun;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final farms = ref.watch(accessibleFarmsProvider).value;
    final assignments = ref.watch(farmAssignmentsProvider).value;
    final repository = ref.read(usersRepositoryProvider);
    final organizationId = ref.watch(userContextProvider).value?.organizationId;

    if (farms == null || farms.isEmpty || organizationId == null) {
      return const SizedBox.shrink();
    }

    final assigned = assignments?[member.userId] ?? const <String>{};

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(
          context.l10n.mbrFarms,
          style: theme.textTheme.labelSmall?.copyWith(
            color: WoussonColors.blueLight,
          ),
        ),
        const SizedBox(height: WoussonSpacing.xs),
        Text(
          member.role == OrgRole.farmManager
              // Le rattachement d'un responsable n'a aucun effet sur ce
              // qu'il voit : `has_farm_access` lui ouvre toute son
              // organisation. Le taire ferait croire a un reglage qui ne
              // fait rien.
              ? context.l10n.mbrSupervisorSeesAll
              : context.l10n.mbrSeesCheckedOnly,
          style: theme.textTheme.bodySmall?.copyWith(
            color: WoussonColors.blueLight,
          ),
        ),
        const SizedBox(height: WoussonSpacing.sm),
        Wrap(
          spacing: WoussonSpacing.sm,
          runSpacing: WoussonSpacing.sm,
          children: <Widget>[
            for (final farm in farms)
              FilterChip(
                label: Text(farm.name),
                selected: assigned.contains(farm.id),
                onSelected: busy
                    ? null
                    : (selected) => onRun(
                        () => selected
                            ? repository.attachToFarm(
                                organizationId: organizationId,
                                farmId: farm.id,
                                userId: member.userId,
                              )
                            : repository.detachFromFarm(
                                farmId: farm.id,
                                userId: member.userId,
                              ),
                      ),
              ),
          ],
        ),
      ],
    );
  }
}
