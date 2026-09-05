import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/wousson_colors.dart';
import '../../../app/theme/wousson_theme.dart';
import '../../../core/errors/user_message.dart';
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
import 'reinvite_manager_sheet.dart';

/// Fiche d'une organisation cliente.
///
/// CE QUE L'EQUIPE WOUSSON GERE, ET RIEN D'AUTRE : le nom de
/// l'organisation, ses fermes, et son responsable. Ni cheptel, ni
/// production, ni finances -- l'ADR-004 lui refuse l'acces RLS aux donnees
/// metier, et cette fiche n'essaie pas de le contourner.
///
/// ON DESACTIVE, ON NE SUPPRIME PAS. Une ferme porte des collectes, des
/// mortalites, des ventes : des annees de saisies. Il n'existe d'ailleurs
/// aucune policy de suppression sur `farms` -- le refus est dans le schema,
/// pas seulement dans l'interface. Fermer une ferme la retire du travail
/// quotidien en laissant son histoire lisible.
///
/// LE CONTACT PASSE PAR L'ADRESSE DU RESPONSABLE. Wousson n'a pas de canal
/// de messagerie : la fiche donne l'adresse et la met dans le
/// presse-papiers. C'est modeste, mais c'est vrai -- un bouton « Envoyer un
/// message » qui n'enverrait rien serait pire.
class OrganizationDetailScreen extends ConsumerWidget {
  const OrganizationDetailScreen({required this.organizationId, super.key});

  final String organizationId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final organizations = ref.watch(platformOrganizationsProvider);

    return organizations.when(
      loading: () => const WoussonLoader(message: 'Chargement du client'),
      error: (error, _) => WoussonErrorState(
        title: 'Client indisponible',
        description:
            'La fiche n a pas pu etre lue. Verifiez votre connexion, puis '
            'reessayez.',
        details: '$error',
        onRetry: () => ref.invalidate(platformOrganizationsProvider),
      ),
      data: (list) {
        final organization = list
            .where((o) => o.id == organizationId)
            .firstOrNull;

        if (organization == null) {
          return const WoussonErrorState(
            title: 'Client introuvable',
            description:
                'Cette organisation n existe plus, ou vous n y avez pas '
                'acces.',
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
              'FERMES',
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: WoussonColors.blueLight,
                letterSpacing: 0.8,
              ),
            ),
            const SizedBox(height: WoussonSpacing.sm),

            if (organization.farms.isEmpty)
              const WoussonCard(
                child: Text(
                  'Aucune ferme. Une organisation sans ferme ne peut rien '
                  'enregistrer.',
                ),
              )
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
              label: 'Supprimer cette organisation',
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
                        '${organization.farms.length} ferme'
                        '${organization.farms.length > 1 ? 's' : ''}, '
                        '${organization.members.length} membre'
                        '${organization.members.length > 1 ? 's' : ''}.',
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
        label: const Text('Ferme'),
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
      setState(() => _error = 'Le nom ne peut pas etre vide.');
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
            action: 'Le nom n a pas pu etre enregistre.',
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
            '${organization.farms.length} ferme'
            '${organization.farms.length > 1 ? 's' : ''}, '
            '${organization.members.length} membre'
            '${organization.members.length > 1 ? 's' : ''}',
            style: theme.textTheme.bodySmall?.copyWith(
              color: WoussonColors.blueLight,
            ),
          ),

          if (_editing) ...<Widget>[
            const SizedBox(height: WoussonSpacing.md),
            WoussonTextField(
              controller: _name,
              label: 'Nom de l organisation',
              helper:
                  'Il figure sur les documents et dans la facturation. Le '
                  'changer ne renomme aucune ferme.',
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
                    label: 'Enregistrer',
                    loading: _saving,
                    onPressed: _saving ? null : _save,
                  ),
                ),
                const SizedBox(width: WoussonSpacing.sm),
                WoussonButton.secondary(
                  label: 'Annuler',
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
              label: 'Modifier',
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
    final manquant = organization.missingLegalMentions;

    return WoussonCard(
      title: 'Identite legale',
      subtitle: organization.legalName ?? 'Non renseignee',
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
                    'Ce client peut emettre des pieces opposables.',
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
              message:
                  'Aucune piece ne peut etre emise : il manque '
                  '${manquant.join(', ')}.',
            ),

          const SizedBox(height: WoussonSpacing.md),

          for (final ligne in <(String, String?)>[
            ('Forme juridique', organization.legalForm),
            ('NIF', organization.taxId),
            ('RCCM', organization.tradeRegister),
            ('Regime fiscal', organization.taxRegime),
            ('Adresse', organization.address),
            ('Telephone', organization.phone),
            ('Courriel', organization.contactEmail),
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
                          color: WoussonColors.blueLight,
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
              label: Text(manquant.isEmpty ? 'Modifier' : 'Completer'),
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
      title: 'Responsable',
      subtitle: 'Il pilote l organisation et invite son equipe',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          // SANS RESPONSABLE ACTIF, L'ORGANISATION EST BLOQUEE : personne
          // ne peut plus inviter. C'est l'anomalie la plus couteuse de la
          // plateforme, et elle doit se voir en rouge -- ET SE CORRIGER
          // D'ICI. Le constat seul laissait la console sans issue : ouvrir
          // un second client etait le seul geste possible.
          if (managers
              .where((m) => m.status == MemberStatus.active)
              .isEmpty) ...<Widget>[
            const WoussonNotification(
              tone: WoussonNotificationTone.error,
              message:
                  'Aucun responsable actif. Personne ne peut inviter ni '
                  'piloter cette organisation.',
            ),
            const SizedBox(height: WoussonSpacing.sm),
            WoussonButton.primary(
              label: 'Reinviter le responsable',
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
                  manager.displayName,
                  style: theme.textTheme.bodyLarge,
                ),
              ),
              WoussonBadge(
                label: active ? 'Actif' : 'Desactive',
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
                color: WoussonColors.blueLight,
              ),
            ),
          const SizedBox(height: WoussonSpacing.xs),
          Row(
            children: <Widget>[
              if (manager.email != null)
                WoussonButton.secondary(
                  label: 'Copier l adresse',
                  icon: Icons.copy_outlined,
                  onPressed: () async {
                    await Clipboard.setData(
                      ClipboardData(text: manager.email!),
                    );
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Adresse copiee')),
                    );
                  },
                ),
              const SizedBox(width: WoussonSpacing.sm),
              WoussonButton.secondary(
                // DESACTIVER, PAS SUPPRIMER. Ses saisies gardent son nom :
                // « collecte creee par Mamadou » doit rester lisible.
                label: active ? 'Desactiver' : 'Reactiver',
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
            action: 'L operation a echoue.',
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
            label: farm.isActive ? 'Active' : 'Fermee',
            tone: farm.isActive
                ? WoussonBadgeTone.positive
                : WoussonBadgeTone.pending,
          ),

          if (_editing) ...<Widget>[
            const SizedBox(height: WoussonSpacing.md),
            WoussonTextField(
              controller: _name,
              label: 'Nom de la ferme',
              enabled: !_busy,
            ),
            const SizedBox(height: WoussonSpacing.sm),
            Row(
              children: <Widget>[
                Expanded(
                  child: WoussonButton.primary(
                    label: 'Enregistrer',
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
                  label: 'Annuler',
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
                  label: 'Renommer',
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
                  label: farm.isActive ? 'Fermer' : 'Rouvrir',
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
                  label: 'Supprimer',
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
