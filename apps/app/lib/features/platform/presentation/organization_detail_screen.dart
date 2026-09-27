import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/wousson_colors.dart';
import '../../../app/theme/wousson_theme.dart';
import '../../../core/errors/user_message.dart';
import '../../../core/i18n/l10n.dart';
import '../../../core/permissions/roles.dart';
import '../../../shared/widgets/wousson_badge.dart';
import '../../../shared/widgets/wousson_button.dart';
import '../../../shared/widgets/wousson_card.dart';
import '../../../shared/widgets/wousson_error_state.dart';
import '../../../shared/widgets/wousson_loader.dart';
import '../../../shared/widgets/wousson_notification.dart';
import '../../../shared/widgets/wousson_text_field.dart';
import '../domain/platform_organization.dart';
import 'create_farm_sheet.dart';
import 'legal_identity_sheet.dart';
import 'organizations_screen.dart'
    show platformOrganizationsProvider, platformRepositoryProvider;
import 'permanent_delete_sheet.dart';
import 'platform_labels.dart';
import 'reinvite_manager_sheet.dart';

/// Fiche d'une organisation cliente.
///
/// CE QUE L'EQUIPE WOUSSON GERE, ET RIEN D'AUTRE : le nom de
/// l'organisation, ses fermes, et son responsable. Ni cheptel, ni
/// production, ni finances, l'ADR-004 lui refuse l'acces RLS aux donnees
/// metier, et cette fiche n'essaie pas de le contourner.
///
/// ON DESACTIVE, ON NE SUPPRIME PAS. Une ferme porte des collectes, des
/// mortalites, des ventes : des annees de saisies. Il n'existe d'ailleurs
/// aucune policy de suppression sur `farms`, le refus est dans le schema,
/// pas seulement dans l'interface. Fermer une ferme la retire du travail
/// quotidien en laissant son histoire lisible.
///
/// LE CONTACT PASSE PAR L'ADRESSE DU RESPONSABLE. Wousson n'a pas de canal
/// de messagerie : la fiche donne l'adresse et la met dans le
/// presse-papiers. C'est modeste, mais c'est vrai, un bouton « Envoyer un
/// message » qui n'enverrait rien serait pire.
class OrganizationDetailScreen extends ConsumerWidget {
  const OrganizationDetailScreen({required this.organizationId, super.key});

  final String organizationId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final organizations = ref.watch(platformOrganizationsProvider);

    return organizations.when(
      loading: () => WoussonLoader(message: context.l10n.platClientLoading),
      error: (error, _) => WoussonErrorState(
        title: context.l10n.platClientUnavailableTitle,
        description: context.l10n.platClientUnavailable,
        details: '$error',
        onRetry: () => ref.invalidate(platformOrganizationsProvider),
      ),
      data: (list) {
        final organization = list
            .where((o) => o.id == organizationId)
            .firstOrNull;

        if (organization == null) {
          return WoussonErrorState(
            title: context.l10n.platClientNotFoundTitle,
            description: context.l10n.platClientNotFound,
          );
        }

        return _Detail(organization: organization);
      },
    );
  }
}

class _Detail extends ConsumerWidget {
  const _Detail({required this.organization});

  final PlatformOrganization organization;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final managers = organization.members
        .where((m) => m.role == OrgRole.farmManager)
        .toList(growable: false);

    return Scaffold(
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(platformOrganizationsProvider);
          await ref.read(platformOrganizationsProvider.future);
        },
        child: ListView(
          padding: const EdgeInsets.all(WoussonSpacing.lg),
          children: <Widget>[
            _IdentityCard(organization: organization),
            const SizedBox(height: WoussonSpacing.lg),

            _LegalIdentityCard(organization: organization),
            const SizedBox(height: WoussonSpacing.lg),

            _ManagersCard(organization: organization, managers: managers),
            const SizedBox(height: WoussonSpacing.lg),

            Text(
              context.l10n.mbrFarms,
              style: Theme.of(
                context,
              ).textTheme.labelSmall?.copyWith(color: WoussonColors.textMuted),
            ),
            const SizedBox(height: WoussonSpacing.sm),

            if (organization.farms.isEmpty)
              WoussonCard(child: Text(context.l10n.platNoFarmInOrg))
            else
              for (final farm in organization.farms) ...<Widget>[
                _FarmCard(farm: farm, organizationId: organization.id),
                const SizedBox(height: WoussonSpacing.md),
              ],

            // TOUT EN BAS, et loin du reste. Cette action n'a rien a
            // faire pres de « Renommer » : on la trouve quand on la
            // cherche, on ne tombe pas dessus.
            const SizedBox(height: WoussonSpacing.xxl),
            WoussonButton.action(
              label: context.l10n.platDeleteOrganisation,
              icon: Icons.delete_forever_outlined,
              expanded: true,
              onPressed: () async {
                final deleted = await showModalBottomSheet<bool>(
                  context: context,
                  isScrollControlled: true,
                  builder: (_) => PermanentDeleteSheet(
                    target: PermanentTarget.organization,
                    id: organization.id,
                    name: organization.name,
                    subtitle:
                        '${farmsAndMembers(organization.farms.length, organization.members.length, context.l10n)}.',
                  ),
                );

                // L'organisation n'existe plus : rester sur sa fiche
                // afficherait un ecran vide sans dire pourquoi.
                if (deleted == true && context.mounted) {
                  context.go('/organizations');
                }
              },
            ),

            const SizedBox(height: WoussonSpacing.xxl * 2),
          ],
        ),
      ),
      // MEME PLACE QUE PARTOUT AILLEURS : en bas a droite, au pouce. Les
      // six autres actions principales du produit y sont deja.
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => showModalBottomSheet<void>(
          context: context,
          isScrollControlled: true,
          builder: (_) => CreateFarmSheet(
            organizationId: organization.id,
            organizationName: organization.name,
          ),
        ),
        icon: const Icon(Icons.add),
        label: Text(context.l10n.platFarm),
      ),
    );
  }
}

/// Nom de l'organisation, et de quoi le corriger.
class _IdentityCard extends ConsumerStatefulWidget {
  const _IdentityCard({required this.organization});

  final PlatformOrganization organization;

  @override
  ConsumerState<_IdentityCard> createState() => _IdentityCardState();
}

class _IdentityCardState extends ConsumerState<_IdentityCard> {
  late final TextEditingController _name = TextEditingController(
    text: widget.organization.name,
  );

  bool _editing = false;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    if (name.isEmpty) {
      setState(() => _error = context.l10n.platNameEmpty);
      return;
    }

    setState(() {
      _saving = true;
      _error = null;
    });

    try {
      await ref
          .read(platformRepositoryProvider)
          .renameOrganization(
            organizationId: widget.organization.id,
            name: name,
          );

      ref.invalidate(platformOrganizationsProvider);
      if (mounted) setState(() => _editing = false);
    } on Object catch (error) {
      if (mounted) {
        setState(
          () => _error = describeFailure(
            error,
            action: context.l10n.platNameSaveFailedAction,
          ).message,
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final organization = widget.organization;

    return WoussonCard(
      title: organization.name,
      subtitle: organization.slug,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(
            farmsAndMembers(
              organization.farms.length,
              organization.members.length,
              context.l10n,
            ),
            style: theme.textTheme.bodySmall?.copyWith(
              color: WoussonColors.textMuted,
            ),
          ),

          if (_editing) ...<Widget>[
            const SizedBox(height: WoussonSpacing.md),
            WoussonTextField(
              controller: _name,
              label: context.l10n.platOrganisationName,
              helper: context.l10n.platOrganisationNameHelper,
              enabled: !_saving,
            ),
            if (_error != null) ...<Widget>[
              const SizedBox(height: WoussonSpacing.sm),
              WoussonNotification.error(message: _error!),
            ],
            const SizedBox(height: WoussonSpacing.md),
            Row(
              children: <Widget>[
                Expanded(
                  child: WoussonButton.primary(
                    label: context.l10n.commonSave,
                    loading: _saving,
                    onPressed: _saving ? null : _save,
                  ),
                ),
                const SizedBox(width: WoussonSpacing.sm),
                WoussonButton.secondary(
                  label: context.l10n.cancel,
                  onPressed: _saving
                      ? null
                      : () => setState(() {
                          _editing = false;
                          _name.text = organization.name;
                          _error = null;
                        }),
                ),
              ],
            ),
          ] else ...<Widget>[
            const SizedBox(height: WoussonSpacing.sm),
            WoussonButton.secondary(
              label: context.l10n.platEdit,
              icon: Icons.edit_outlined,
              onPressed: () => setState(() => _editing = true),
            ),
          ],
        ],
      ),
    );
  }
}

/// Le responsable : qui pilote, et comment le joindre.

/// Ce que le client imprimera en tete de ses pieces.
///
/// LA CONSOLE DIT CE QUI MANQUE, et le dit ici plutot que de laisser le
/// responsable decouvrir le refus au moment ou il veut remettre une facture
/// a un client. Une organisation ouverte sans NIF est une organisation qui
/// ne peut rien justifier.
class _LegalIdentityCard extends StatelessWidget {
  const _LegalIdentityCard({required this.organization});

  final PlatformOrganization organization;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final manquant = organization.missingLegalMentionsIn(context.l10n);

    return WoussonCard(
      title: context.l10n.platLegalIdentity,
      subtitle: organization.legalName ?? context.l10n.lsNotProvidedFem,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (manquant.isEmpty)
            Row(
              children: <Widget>[
                const Icon(
                  Icons.verified_outlined,
                  size: 16,
                  color: WoussonColors.bluePrimary,
                ),
                const SizedBox(width: WoussonSpacing.xs),
                Expanded(
                  child: Text(
                    context.l10n.platCanIssue,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: WoussonColors.bluePrimary,
                    ),
                  ),
                ),
              ],
            )
          else
            WoussonNotification(
              tone: WoussonNotificationTone.warning,
              message: context.l10n.platCannotIssue(manquant.join(', ')),
            ),

          const SizedBox(height: WoussonSpacing.md),

          for (final ligne in <(String, String?)>[
            (context.l10n.platLegalForm, organization.legalForm),
            ('NIF', organization.taxId),
            ('RCCM', organization.tradeRegister),
            (context.l10n.platTaxRegime, organization.taxRegime),
            (context.l10n.platAddress, organization.address),
            (context.l10n.commonPhone, organization.phone),
            (context.l10n.platEmail, organization.contactEmail),
          ])
            if (ligne.$2 != null)
              Padding(
                padding: const EdgeInsets.only(bottom: WoussonSpacing.xs),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    SizedBox(
                      width: 110,
                      child: Text(
                        ligne.$1,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: WoussonColors.textMuted,
                        ),
                      ),
                    ),
                    Expanded(
                      child: Text(ligne.$2!, style: theme.textTheme.bodySmall),
                    ),
                  ],
                ),
              ),

          const SizedBox(height: WoussonSpacing.sm),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              icon: const Icon(Icons.edit_outlined, size: 18),
              label: Text(
                manquant.isEmpty
                    ? context.l10n.platEdit
                    : context.l10n.platComplete,
              ),
              onPressed: () => showModalBottomSheet<void>(
                context: context,
                isScrollControlled: true,
                builder: (_) => LegalIdentitySheet(organization: organization),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ManagersCard extends ConsumerWidget {
  const _ManagersCard({required this.organization, required this.managers});

  final PlatformOrganization organization;
  final List<PlatformMember> managers;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return WoussonCard(
      title: context.l10n.platSupervisor,
      subtitle: context.l10n.platSupervisorSubtitle,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          // SANS RESPONSABLE ACTIF, L'ORGANISATION EST BLOQUEE : personne
          // ne peut plus inviter. C'est l'anomalie la plus couteuse de la
          // plateforme, et elle doit se voir en rouge, ET SE CORRIGER
          // D'ICI. Le constat seul laissait la console sans issue : ouvrir
          // un second client etait le seul geste possible.
          if (managers
              .where((m) => m.status == MemberStatus.active)
              .isEmpty) ...<Widget>[
            WoussonNotification(
              tone: WoussonNotificationTone.error,
              message: context.l10n.platNoActiveSupervisor,
            ),
            const SizedBox(height: WoussonSpacing.sm),
            WoussonButton.primary(
              label: context.l10n.platReinviteSupervisor,
              icon: Icons.mail_outline,
              expanded: true,
              onPressed: () => showModalBottomSheet<void>(
                context: context,
                isScrollControlled: true,
                builder: (_) => ReinviteManagerSheet(
                  organizationId: organization.id,
                  organizationName: organization.name,
                  // L'adresse d'un responsable ecarte est deja connue ;
                  // celle d'une invitation jamais acceptee ne l'est pas,
                  // faute de ligne de membre a lire.
                  initialEmail: managers
                      .map((m) => m.email)
                      .whereType<String>()
                      .firstOrNull,
                ),
              ),
            ),
            const SizedBox(height: WoussonSpacing.md),
          ],

          for (final manager in managers)
            _ManagerRow(manager: manager, organizationId: organization.id),
        ],
      ),
    );
  }
}

class _ManagerRow extends ConsumerWidget {
  const _ManagerRow({required this.manager, required this.organizationId});

  final PlatformMember manager;
  final String organizationId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final active = manager.status == MemberStatus.active;

    return Padding(
      padding: const EdgeInsets.only(bottom: WoussonSpacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  manager.displayNameIn(context.l10n),
                  style: theme.textTheme.bodyLarge,
                ),
              ),
              WoussonBadge(
                label: active
                    ? context.l10n.platActive
                    : context.l10n.platDisabled,
                tone: active
                    ? WoussonBadgeTone.positive
                    : WoussonBadgeTone.pending,
              ),
            ],
          ),
          if (manager.email != null)
            Text(
              manager.email!,
              style: theme.textTheme.bodySmall?.copyWith(
                color: WoussonColors.textMuted,
              ),
            ),
          const SizedBox(height: WoussonSpacing.xs),
          Row(
            children: <Widget>[
              if (manager.email != null)
                WoussonButton.secondary(
                  label: context.l10n.platCopyAddress,
                  icon: Icons.copy_outlined,
                  onPressed: () async {
                    await Clipboard.setData(
                      ClipboardData(text: manager.email!),
                    );
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text(context.l10n.platAddressCopied)),
                    );
                  },
                ),
              const SizedBox(width: WoussonSpacing.sm),
              WoussonButton.secondary(
                // DESACTIVER, PAS SUPPRIMER. Ses saisies gardent son nom :
                // « collecte creee par Mamadou » doit rester lisible.
                label: active
                    ? context.l10n.platDeactivate
                    : context.l10n.platReactivate,
                onPressed: () => ref
                    .read(platformRepositoryProvider)
                    .setMemberStatus(
                      userId: manager.userId,
                      organizationId: organizationId,
                      status: active ? 'disabled' : 'active',
                    )
                    .then((_) {
                      ref.invalidate(platformOrganizationsProvider);
                    }),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Une ferme de l'organisation, avec ses deux actions.
class _FarmCard extends ConsumerStatefulWidget {
  const _FarmCard({required this.farm, required this.organizationId});

  final PlatformFarm farm;
  final String organizationId;

  @override
  ConsumerState<_FarmCard> createState() => _FarmCardState();
}

class _FarmCardState extends ConsumerState<_FarmCard> {
  late final TextEditingController _name = TextEditingController(
    text: widget.farm.name,
  );

  bool _editing = false;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action) async {
    setState(() {
      _busy = true;
      _error = null;
    });

    try {
      await action();
      ref.invalidate(platformOrganizationsProvider);
      if (mounted) setState(() => _editing = false);
    } on Object catch (error) {
      if (mounted) {
        setState(
          () => _error = describeFailure(
            error,
            action: context.l10n.commonOperationFailedAction,
          ).message,
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final repository = ref.read(platformRepositoryProvider);
    final farm = widget.farm;

    return WoussonCard(
      title: farm.name,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          WoussonBadge(
            label: farm.isActive
                ? context.l10n.platFarmActive
                : context.l10n.platFarmClosed,
            tone: farm.isActive
                ? WoussonBadgeTone.positive
                : WoussonBadgeTone.pending,
          ),

          if (_editing) ...<Widget>[
            const SizedBox(height: WoussonSpacing.md),
            WoussonTextField(
              controller: _name,
              label: context.l10n.platFarmName,
              enabled: !_busy,
            ),
            const SizedBox(height: WoussonSpacing.sm),
            Row(
              children: <Widget>[
                Expanded(
                  child: WoussonButton.primary(
                    label: context.l10n.commonSave,
                    loading: _busy,
                    onPressed: _busy
                        ? null
                        : () => _run(
                            () => repository.updateFarm(
                              farmId: farm.id,
                              name: _name.text.trim(),
                            ),
                          ),
                  ),
                ),
                const SizedBox(width: WoussonSpacing.sm),
                WoussonButton.secondary(
                  label: context.l10n.cancel,
                  onPressed: _busy
                      ? null
                      : () => setState(() {
                          _editing = false;
                          _name.text = farm.name;
                        }),
                ),
              ],
            ),
          ] else ...<Widget>[
            const SizedBox(height: WoussonSpacing.sm),
            Row(
              children: <Widget>[
                WoussonButton.secondary(
                  label: context.l10n.platRename,
                  icon: Icons.edit_outlined,
                  onPressed: _busy
                      ? null
                      : () => setState(() => _editing = true),
                ),
                const SizedBox(width: WoussonSpacing.sm),
                WoussonButton.secondary(
                  // FERMER N'EST PAS SUPPRIMER. Une ferme fermee quitte le
                  // travail quotidien et garde son histoire ; c'est le
                  // geste courant. La suppression est a cote, en rouge.
                  label: farm.isActive
                      ? context.l10n.platClose
                      : context.l10n.platReopen,
                  onPressed: _busy
                      ? null
                      : () => _run(
                          () => repository.setFarmActive(
                            farmId: farm.id,
                            active: !farm.isActive,
                          ),
                        ),
                ),
                const SizedBox(width: WoussonSpacing.sm),
                WoussonButton.action(
                  label: context.l10n.platDelete,
                  icon: Icons.delete_forever_outlined,
                  onPressed: _busy
                      ? null
                      : () => showModalBottomSheet<bool>(
                          context: context,
                          isScrollControlled: true,
                          builder: (_) => PermanentDeleteSheet(
                            target: PermanentTarget.farm,
                            id: farm.id,
                            name: farm.name,
                          ),
                        ),
                ),
              ],
            ),
          ],

          if (_error != null) ...<Widget>[
            const SizedBox(height: WoussonSpacing.sm),
            WoussonNotification.error(message: _error!),
          ],
        ],
      ),
    );
  }
}
