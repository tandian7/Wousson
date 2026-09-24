import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/providers.dart';
import '../../../app/shell/navigation_groups.dart';
import '../../../app/shell/navigation_layout.dart';
import '../../../app/theme/wousson_colors.dart';
import '../../../app/theme/wousson_theme.dart';
import '../../../core/errors/user_message.dart';
import '../../../core/i18n/l10n.dart';
import '../../../core/identity/user_context.dart';
import '../../../core/permissions/roles.dart';
import '../../../shared/widgets/wousson_badge.dart';
import '../../../shared/widgets/wousson_button.dart';
import '../../../shared/widgets/wousson_card.dart';
import '../../../shared/widgets/wousson_error_state.dart';
import '../../../shared/widgets/wousson_loader.dart';
import '../../../shared/widgets/wousson_notification.dart';
import '../../../shared/widgets/wousson_site_link.dart';
import 'profile_panel.dart';

/// Ecran Compte.
///
/// QUI JE SUIS, ET OU ALLER.
///
/// DEUX PRESENTATIONS, UN REGISTRE (ADR-007), et elles ne montrent pas la
/// meme chose parce qu'elles n'ont pas les memes portes.
///
/// Sur TELEPHONE, l'onglet Compte s'ouvre sur une FICHE EN LECTURE :
/// avatar, nom, role, organisation. Il se touche a chaque passage d'un
/// onglet a l'autre ; y deposer trois champs de saisie mettait un
/// formulaire sous le pouce de quelqu'un qui voulait seulement verifier
/// sous quel nom il travaille. La modification vit dans Parametres.
///
/// Au-dela de 1200 px, la sidebar porte le menu du profil, et c'est ce
/// menu qui designe cet ecran : il est alors la destination du profil, et
/// porte le formulaire. La rubrique Profil disparait des Parametres.
///
/// Les blocs intermediaires disparaissent aussi quand la sidebar les
/// porte : ils seraient une seconde porte vers la meme piece.
///
/// L'ATTENTE ET LA PANNE SE DISENT ICI. Sans cette enveloppe, un reseau
/// coupe donnerait une fiche vide qu'on prendrait pour un profil sans
/// nom.
class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final contextAsync = ref.watch(userContextProvider);

    return contextAsync.when(
      loading: () => WoussonLoader(message: context.l10n.profileLoading),
      error: (error, _) => WoussonErrorState(
        title: context.l10n.profileUnavailableTitle,
        description: context.l10n.profileUnavailableDescription,
        details: '$error',
        onRetry: () => ref.invalidate(serverUserContextProvider),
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
    // Au-dela de 1200 px la sidebar porte deja ces entrees (ADR-007) :
    // les repeter ferait deux portes vers la meme piece.
    final withSidebar =
        WoussonLayout.of(MediaQuery.sizeOf(buildContext).width) ==
        WoussonLayout.desktop;

    final extras = withSidebar
        ? const <AppTab>[]
        : extrasFor(ref.watch(accessProvider));

    return ListView(
      padding: const EdgeInsets.all(WoussonSpacing.lg),
      children: <Widget>[
        // La fiche sur telephone, le formulaire sur grand ecran.
        if (withSidebar)
          const ProfilePanel()
        else
          _IdentityCard(context: context),

        // Le complement de la barre : ce que le role peut faire mais trop
        // rarement pour meriter un onglet.
        if (extras.isNotEmpty) ...<Widget>[
          const SizedBox(height: WoussonSpacing.lg),
          _SectionTitle(buildContext.l10n.profileSectionMore),
          const SizedBox(height: WoussonSpacing.sm),
          _LinkGroup(entries: extras),
        ],

        // TOUT CECI EST DANS LE MENU DU PROFIL quand la sidebar est la :
        // l'aide, les parametres, les textes legaux et la deconnexion y
        // sont a un clic. Les repeter sous le formulaire faisait une page
        // qui n'en finissait pas.
        //
        // Sur telephone il n'y a pas de menu, et ce sont les SEULES portes
        // vers les parametres, les documents legaux et la sortie de
        // session : les retirer la enfermerait l'utilisateur.
        if (!withSidebar) ...<Widget>[
          const SizedBox(height: WoussonSpacing.lg),
          _SectionTitle(buildContext.l10n.profileSectionHelp),
          const SizedBox(height: WoussonSpacing.sm),
          const WoussonSiteLinkGroup(entries: SiteSections.resources),

          const SizedBox(height: WoussonSpacing.lg),
          const _LinkGroup(entries: AccountSections.settings),

          // Ces textes vivent sur le site : les entrees ouvrent le
          // navigateur plutot qu'un ecran qui en porterait une copie.
          const SizedBox(height: WoussonSpacing.lg),
          const _SectionTitle('Wousson'),
          const SizedBox(height: WoussonSpacing.sm),
          const WoussonSiteLinkGroup(entries: SiteSections.company),

          const SizedBox(height: WoussonSpacing.lg),
          _SectionTitle(buildContext.l10n.profileSectionLegal),
          const SizedBox(height: WoussonSpacing.sm),
          const WoussonSiteLinkGroup(entries: SiteSections.legal),

          const SizedBox(height: WoussonSpacing.lg),
          const _SignOutButton(),

          const SizedBox(height: WoussonSpacing.md),
        ],
      ],
    );
  }
}

/// Quitter la session.
///
/// RIEN NE DOIT POUVOIR RETENIR QUELQU'UN DANS SA SESSION. Depuis ADR-008
/// il n'y a plus rien a nettoyer sur l'appareil, donc plus rien qui puisse
/// s'interposer entre le bouton et la deconnexion.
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
        // Le silence laisserait croire a un bouton mort, et l'utilisateur
        // repartirait en pensant sa session fermee.
        _error = describeFailure(
          error,
          action: context.l10n.commonSignOutFailedAction,
        ).message;
      });
    }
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
          label: context.l10n.commonSignOut,
          icon: Icons.logout_outlined,
          expanded: true,
          loading: _busy,
          onPressed: _busy ? null : _signOut,
        ),
      ],
    );
  }
}

/// Photo, nom, adresse et role : la fiche du haut.
///
/// LA PHOTO EST ICI PARCE QUE C'EST ICI QU'ON SE RECONNAIT. La fiche
/// repond a « qui suis-je, dans quelle organisation, avec quel role » ;
/// l'y montrer en initiale alors que le compte en porte une vraie donnait
/// l'impression que le depot n'avait pas pris.
///
/// L'INITIALE RESTE DESSOUS. Elle s'affiche pendant le chargement de
/// l'image, et si celui-ci echoue, une URL signee expire, un reseau
/// tombe, plutot qu'un cercle vide.
class _IdentityCard extends ConsumerWidget {
  const _IdentityCard({required this.context});

  final UserContext context;

  @override
  Widget build(BuildContext buildContext, WidgetRef ref) {
    final theme = Theme.of(buildContext);
    final l10n = buildContext.l10n;
    final url = ref.watch(avatarUrlProvider).value;

    return WoussonCard(
      child: Row(
        children: <Widget>[
          CircleAvatar(
            radius: 28,
            backgroundColor: WoussonColors.blueLightest,
            foregroundImage: url == null ? null : NetworkImage(url),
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
                  context.fullName ?? l10n.profileNoName,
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
                // L'equipe plateforme n'a pas de role d'organisation.
                if (context.isPlatformAdmin)
                  WoussonBadge(
                    label: l10n.profileWoussonAdmin,
                    icon: Icons.shield_outlined,
                    tone: WoussonBadgeTone.positive,
                  )
                else
                  WoussonBadge(label: roleLabel(context.role, l10n)),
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
        label,
        style: Theme.of(
          context,
        ).textTheme.labelSmall?.copyWith(color: WoussonColors.blueLight),
      ),
    );
  }
}

/// Groupe de liens. Les entrees viennent de `navigation_groups.dart`, deja
/// filtrees par permission : cette classe n'en decide aucune.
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
                entry.label.of(context.l10n),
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
String roleLabel(OrgRole? role, AppLocalizations l) => switch (role) {
  OrgRole.farmManager => l.roleFarmManager,
  OrgRole.farmOperator => l.roleFarmOperator,
  null => l.roleNone,
};
