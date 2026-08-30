import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/providers.dart';
import '../../../app/shell/navigation_groups.dart';
import '../../../app/shell/navigation_layout.dart';
import '../../../app/theme/wousson_colors.dart';
import '../../../app/theme/wousson_theme.dart';
import '../../../core/config/app_config.dart';
import '../../../core/identity/user_context.dart';
import '../../../core/permissions/roles.dart';
import '../../../shared/widgets/wousson_badge.dart';
import '../../../shared/widgets/wousson_button.dart';
import '../../../shared/widgets/wousson_card.dart';
import '../../../shared/widgets/wousson_error_state.dart';
import '../../../shared/widgets/wousson_loader.dart';
import '../../../shared/widgets/wousson_notification.dart';

/// Ecran Compte.
///
/// STRUCTURE IDENTIQUE POUR TOUS LES PROFILS, de l'agent terrain a
/// l'administrateur Wousson, dans cet ordre :
///
///   1. identite : nom, adresse, role
///   2. les fonctionnalites du role qui n'ont pas d'onglet
///   3. guide d'utilisation et centre d'aide
///   4. parametres
///   5. a propos, informations legales, notes de plateforme
///   6. deconnexion
///   7. version de l'application
///
/// Seul le bloc 2 varie d'un role a l'autre, et il est calcule a partir de
/// `RoleExtras` : declaration ∩ permissions. Tout le reste est commun, au
/// meme endroit, pour que l'ecran s'apprenne une fois pour toutes.
///
/// Tout ce qui touche a l'identite vient de `current_user_context()`, donc
/// du serveur. Rien n'y est modifiable ici : changer son nom ou son mot de
/// passe demandera ses propres regles, et vivra dans les parametres.
class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final contextAsync = ref.watch(userContextProvider);

    return contextAsync.when(
      loading: () => const WoussonLoader(message: 'Chargement de votre profil'),
      error: (error, _) => WoussonErrorState(
        title: 'Profil indisponible',
        description: 'Vos informations n ont pas pu etre chargees.',
        details: '$error',
        onRetry: () => ref.invalidate(userContextProvider),
      ),
      data: (userContext) => _ProfileView(context: userContext),
    );
  }
}

class _ProfileView extends ConsumerWidget {
  const _ProfileView({required this.context});

  final UserContext context;

  @override
  Widget build(BuildContext buildContext, WidgetRef ref) {
    final theme = Theme.of(buildContext);
    final extras = extrasFor(ref.watch(accessProvider));

    return ListView(
      padding: const EdgeInsets.all(WoussonSpacing.lg),
      children: <Widget>[
        // --- 1. Qui suis-je ------------------------------------------------
        _IdentityCard(context: context),

        // --- 2. Ce que je peux faire, hors onglets -------------------------
        //
        // Le complement exact de la barre : ce que le role peut faire mais
        // qu'il fait trop rarement pour meriter un onglet. Une section vide
        // ne s'affiche pas — mieux vaut rien qu'un titre suivi du neant.
        if (extras.isNotEmpty) ...<Widget>[
          const SizedBox(height: WoussonSpacing.lg),
          const _SectionTitle('Autres fonctionnalites'),
          const SizedBox(height: WoussonSpacing.sm),
          _LinkGroup(entries: extras),
        ],

        // --- 3. Apprendre et se faire aider --------------------------------
        const SizedBox(height: WoussonSpacing.lg),
        const _SectionTitle('Aide'),
        const SizedBox(height: WoussonSpacing.sm),
        const _LinkGroup(entries: AccountSections.assistance),

        // --- 4. Reglages ---------------------------------------------------
        const SizedBox(height: WoussonSpacing.lg),
        const _LinkGroup(entries: AccountSections.settings),

        // --- 5. L'editeur, le droit, les changements -----------------------
        const SizedBox(height: WoussonSpacing.lg),
        const _SectionTitle('Wousson'),
        const SizedBox(height: WoussonSpacing.sm),
        const _LinkGroup(entries: AccountSections.about),

        // --- 6. Partir -----------------------------------------------------
        const SizedBox(height: WoussonSpacing.lg),
        const _SignOutButton(),

        // --- 7. Quelle version ai-je entre les mains ? ---------------------
        //
        // En clair et en bas : c'est la premiere question posee au support
        // quand quelque chose ne se comporte pas comme prevu.
        const SizedBox(height: WoussonSpacing.lg),
        Center(
          child: Text(
            'Wousson ${AppConfig.appVersion}',
            style: theme.textTheme.bodySmall?.copyWith(
              color: WoussonColors.blueLight,
            ),
          ),
        ),
        const SizedBox(height: WoussonSpacing.md),
      ],
    );
  }
}

/// Quitter la session.
///
/// RIEN NE DOIT POUVOIR RETENIR QUELQU'UN DANS SA SESSION.
///
/// Le defaut d'origine, garde en memoire : l'effacement de la ferme
/// choisie -- une ecriture dans la base locale -- precedait la deconnexion.
/// Sur une plateforme ou cette base ne s'ouvrait pas, l'attente levait et
/// l'utilisateur restait connecte sans le moindre message.
///
/// Depuis ADR-008 il n'y a plus rien a nettoyer sur l'appareil, et donc
/// plus rien qui puisse s'interposer.
class _SignOutButton extends ConsumerStatefulWidget {
  const _SignOutButton();

  @override
  ConsumerState<_SignOutButton> createState() => _SignOutButtonState();
}

class _SignOutButtonState extends ConsumerState<_SignOutButton> {
  bool _busy = false;
  String? _error;

  Future<void> _signOut() async {
    setState(() {
      _busy = true;
      _error = null;
    });

    try {
      await ref.read(authRepositoryProvider).signOut();
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        // Un echec de deconnexion se dit. Le silence laisserait croire a un
        // bouton mort, et l'utilisateur repartirait en pensant sa session
        // fermee.
        _error = 'La deconnexion a echoue. $error';
      });
      return;
    }

    // Rien a nettoyer sur l'appareil : depuis ADR-008, la ferme choisie ne
    // vit qu'en memoire et le perimetre est redemande au serveur a chaque
    // session. L'utilisateur suivant ne peut donc plus ouvrir
    // l'application sur la ferme du precedent.
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (_error != null) ...<Widget>[
          WoussonNotification.error(
            message: _error!,
            onDismiss: () => setState(() => _error = null),
          ),
          const SizedBox(height: WoussonSpacing.md),
        ],
        WoussonButton.secondary(
          label: 'Se deconnecter',
          icon: Icons.logout_outlined,
          expanded: true,
          loading: _busy,
          onPressed: _busy ? null : _signOut,
        ),
      ],
    );
  }
}

/// Nom, adresse et role : les trois lignes du haut.
class _IdentityCard extends StatelessWidget {
  const _IdentityCard({required this.context});

  final UserContext context;

  @override
  Widget build(BuildContext buildContext) {
    final theme = Theme.of(buildContext);

    return WoussonCard(
      child: Row(
        children: <Widget>[
          CircleAvatar(
            radius: 28,
            backgroundColor: WoussonColors.blueLightest,
            child: Text(
              (context.fullName ?? context.email ?? '?').characters.first
                  .toUpperCase(),
              style: theme.textTheme.titleLarge?.copyWith(
                color: WoussonColors.bluePrimary,
              ),
            ),
          ),
          const SizedBox(width: WoussonSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  context.fullName ?? 'Sans nom',
                  style: theme.textTheme.titleMedium,
                ),
                if (context.email != null)
                  Text(
                    context.email!,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: WoussonColors.blueLight,
                    ),
                  ),
                const SizedBox(height: WoussonSpacing.xs),
                // Troisieme ligne : le role. L'equipe plateforme n'a pas de
                // role d'organisation — son appartenance a Wousson en tient
                // lieu.
                if (context.isPlatformAdmin)
                  const WoussonBadge(
                    label: 'Admin Wousson',
                    icon: Icons.shield_outlined,
                    tone: WoussonBadgeTone.positive,
                  )
                else
                  WoussonBadge(label: roleLabel(context.role)),
                if (context.organizationName != null) ...<Widget>[
                  const SizedBox(height: WoussonSpacing.xs),
                  Text(
                    context.organizationName!,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: WoussonColors.blueLight,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: WoussonSpacing.xs),
      child: Text(
        label.toUpperCase(),
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
          color: WoussonColors.blueLight,
          letterSpacing: 0.8,
        ),
      ),
    );
  }
}

/// Groupe de liens, tous construits pareil.
///
/// Les entrees viennent de `navigation_groups.dart` et sont deja filtrees
/// par permission : cette classe n'en decide aucune, elle les rend.
class _LinkGroup extends StatelessWidget {
  const _LinkGroup({required this.entries});

  final List<AppTab> entries;

  @override
  Widget build(BuildContext context) {
    return WoussonCard(
      padding: EdgeInsets.zero,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          for (var i = 0; i < entries.length; i++) ...<Widget>[
            if (i > 0) const Divider(height: 1, indent: WoussonSpacing.xl),
            _LinkRow(entry: entries[i]),
          ],
        ],
      ),
    );
  }
}

class _LinkRow extends StatelessWidget {
  const _LinkRow({required this.entry});

  final AppTab entry;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () => context.go(entry.path),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: WoussonSpacing.md,
          vertical: WoussonSpacing.md,
        ),
        child: Row(
          children: <Widget>[
            Icon(entry.icon, color: WoussonColors.bluePrimary, size: 22),
            const SizedBox(width: WoussonSpacing.md),
            Expanded(
              child: Text(
                entry.label,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ),
            const Icon(
              Icons.chevron_right,
              color: WoussonColors.blueLight,
              size: 20,
            ),
          ],
        ),
      ),
    );
  }
}

/// Libelle lisible d'un role d'organisation.
String roleLabel(OrgRole? role) => switch (role) {
  OrgRole.farmManager => 'Responsable ferme',
  OrgRole.farmOperator => 'Gestionnaire ferme',
  OrgRole.fieldAgent => 'Agent terrain',
  null => 'Sans role',
};
