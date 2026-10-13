import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/i18n/l10n.dart';
import '../../core/links/public_site.dart';
import '../../shared/widgets/wousson_icon.dart';
import '../providers.dart';
import '../theme/wousson_colors.dart';
import '../theme/wousson_theme.dart';
import 'nav_label.dart';

/// Ce qu'une entree du menu declenche.
sealed class ProfileMenuAction {
  const ProfileMenuAction();
}

/// Mene a un ecran de l'application.
class OpenRoute extends ProfileMenuAction {
  const OpenRoute(this.path);

  /// Destination complete, requete comprise : `/parametres?tab=securite`.
  final String path;

  /// La route seule. `?tab=` designe une rubrique DANS un ecran, pas un
  /// ecran : le registre des routes ne la connait pas, et n'a pas a la
  /// connaitre.
  String get route => path.split('?').first;
}

/// Ouvre une page du site public.
class OpenSite extends ProfileMenuAction {
  const OpenSite(this.page);
  final PublicSitePage page;
}

/// Quitte la session.
class SignOut extends ProfileMenuAction {
  const SignOut();
}

class ProfileMenuEntry {
  const ProfileMenuEntry({
    required this.label,
    required this.icon,
    required this.action,
    this.glyph,
    this.destructive = false,
  });

  final NavLabel label;
  final IconData icon;

  /// L'icone metier, quand l'entree en a une. Elle remplace [icon].
  final WoussonGlyph? glyph;
  final ProfileMenuAction action;

  /// Seule la deconnexion l'est. `docs/design-system.md` : le rouge est un
  /// accent, il perd son sens des qu'il sert deux fois.
  final bool destructive;
}

/// Les trois blocs du menu, dans l'ordre.
///
/// LE COMPTE, PUIS LE DROIT, PUIS LA SORTIE. Un utilisateur qui ouvre ce
/// menu vient regler quelque chose neuf fois sur dix ; la deconnexion est
/// en bas, seule, apres un filet.
const List<List<ProfileMenuEntry>> profileMenuBlocks = <List<ProfileMenuEntry>>[
  <ProfileMenuEntry>[
    // DEUX PORTES, PAS QUATRE. Le profil a son ecran ; la securite, les
    // notifications et l'affichage sont des rubriques de Parametres, et
    // les lister ici les montrerait deux fois.
    ProfileMenuEntry(
      label: NavLabel.myProfile,
      icon: Icons.person_outline,
      glyph: WoussonGlyph.monProfil,
      action: OpenRoute('/account'),
    ),
    ProfileMenuEntry(
      label: NavLabel.settings,
      icon: Icons.settings_outlined,
      action: OpenRoute('/parametres'),
    ),
  ],
  <ProfileMenuEntry>[
    ProfileMenuEntry(
      label: NavLabel.helpAndSupport,
      icon: Icons.support_agent_outlined,
      // Le centre d'aide renvoie lui-meme au guide : une seule entree,
      // aucun des deux perdu.
      action: OpenSite(PublicSitePage.help),
    ),
    ProfileMenuEntry(
      label: NavLabel.privacyPolicy,
      icon: Icons.shield_outlined,
      action: OpenSite(PublicSitePage.privacy),
    ),
    ProfileMenuEntry(
      label: NavLabel.legalNotice,
      icon: Icons.gavel_outlined,
      action: OpenSite(PublicSitePage.legal),
    ),
    ProfileMenuEntry(
      label: NavLabel.termsOfUse,
      icon: Icons.description_outlined,
      action: OpenSite(PublicSitePage.terms),
    ),
  ],
  <ProfileMenuEntry>[
    ProfileMenuEntry(
      label: NavLabel.signOut,
      icon: Icons.logout_outlined,
      action: SignOut(),
      destructive: true,
    ),
  ],
];

/// Le menu du profil, sur grand ecran.
///
/// UN MENU, PAS UNE PAGE. « Mon profil » menait a un ecran entier pour y
/// choisir ensuite ou aller : deux gestes et une page de plus pour changer
/// un mot de passe. Le menu remonte ces choix au clic.
///
/// SUR GRAND ECRAN SEULEMENT. La barre laterale n'existe pas en dessous de
/// 1200 px, et sur telephone la fiche Compte reste le chemin : elle a la
/// place, un menu flottant ne l'aurait pas.
class ProfileMenuButton extends ConsumerStatefulWidget {
  const ProfileMenuButton({required this.collapsed, super.key});

  final bool collapsed;

  @override
  ConsumerState<ProfileMenuButton> createState() => _ProfileMenuButtonState();
}

class _ProfileMenuButtonState extends ConsumerState<ProfileMenuButton> {
  final _controller = MenuController();
  bool _signingOut = false;

  Future<void> _run(ProfileMenuAction action) async {
    switch (action) {
      case OpenRoute(:final path):
        context.go(path);

      case OpenSite(:final page):
        final site = ref.read(publicSiteProvider);
        final messenger = ScaffoldMessenger.maybeOf(context);
        final l10n = context.l10n;
        final failure = await site.open(page);
        if (failure == null || messenger == null) return;
        messenger.showSnackBar(
          SnackBar(content: Text(site.explain(failure, page, l10n))),
        );

      case SignOut():
        if (_signingOut) return;
        setState(() => _signingOut = true);
        final messenger = ScaffoldMessenger.maybeOf(context);
        final failed = context.l10n.navSignOutFailed;
        try {
          await ref.read(authRepositoryProvider).signOut();
        } on Object {
          // Un echec de deconnexion se dit : sans message, l'utilisateur
          // repart en croyant sa session fermee.
          messenger?.showSnackBar(SnackBar(content: Text(failed)));
        } finally {
          if (mounted) setState(() => _signingOut = false);
        }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return MenuAnchor(
      controller: _controller,
      // AU-DESSUS DU BOUTON. Le profil est le dernier repere de la barre :
      // un menu deroulant vers le bas sortirait de l'ecran.
      alignmentOffset: const Offset(0, -8),
      style: MenuStyle(
        alignment: Alignment.topLeft,
        backgroundColor: const WidgetStatePropertyAll<Color>(
          WoussonColors.white,
        ),
        shape: WidgetStatePropertyAll<OutlinedBorder>(
          RoundedRectangleBorder(
            borderRadius: WoussonRadius.cardBorder,
            side: const BorderSide(color: WoussonColors.border),
          ),
        ),
        padding: const WidgetStatePropertyAll<EdgeInsets>(
          EdgeInsets.symmetric(vertical: WoussonSpacing.sm),
        ),
      ),
      menuChildren: <Widget>[
        for (var block = 0; block < profileMenuBlocks.length; block++) ...[
          if (block > 0)
            const Padding(
              padding: EdgeInsets.symmetric(
                horizontal: WoussonSpacing.md,
                vertical: WoussonSpacing.xs,
              ),
              child: Divider(height: 1, color: WoussonColors.border),
            ),
          for (final entry in profileMenuBlocks[block])
            MenuItemButton(
              leadingIcon: switch (entry.glyph) {
                final glyph? => WoussonIcon(
                  glyph,
                  size: 20,
                  color: WoussonColors.textMuted,
                ),
                null => Icon(
                  entry.icon,
                  size: 20,
                  color: entry.destructive
                      ? WoussonColors.redAccent
                      : WoussonColors.textMuted,
                ),
              },
              onPressed: () => _run(entry.action),
              child: Text(
                entry.label.of(context.l10n),
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: entry.destructive
                      ? WoussonColors.redAccent
                      : WoussonColors.neutralInk,
                ),
              ),
            ),
        ],
      ],
      builder: (context, controller, _) {
        final row = Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: WoussonSpacing.sm,
            vertical: WoussonSpacing.sm + WoussonSpacing.xs,
          ),
          child: Row(
            mainAxisAlignment: widget.collapsed
                ? MainAxisAlignment.center
                : MainAxisAlignment.start,
            children: <Widget>[
              const WoussonIcon(
                WoussonGlyph.monProfil,
                size: 20,
                color: WoussonColors.blueLight,
              ),
              if (!widget.collapsed) ...<Widget>[
                const SizedBox(width: WoussonSpacing.sm),
                Expanded(
                  child: Text(
                    context.l10n.navMyProfile,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: WoussonColors.blueLightest,
                    ),
                  ),
                ),
                Icon(
                  controller.isOpen
                      ? Icons.keyboard_arrow_down
                      : Icons.keyboard_arrow_up,
                  size: 18,
                  color: WoussonColors.blueLight,
                ),
              ],
            ],
          ),
        );

        return Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: WoussonSpacing.sm,
            vertical: 1,
          ),
          child: Material(
            color: controller.isOpen
                ? WoussonColors.blueSelected
                : Colors.transparent,
            borderRadius: WoussonRadius.controlBorder,
            child: InkWell(
              onTap: () =>
                  controller.isOpen ? controller.close() : controller.open(),
              borderRadius: WoussonRadius.controlBorder,
              child: widget.collapsed
                  ? Tooltip(message: context.l10n.navMyProfile, child: row)
                  : row,
            ),
          ),
        );
      },
    );
  }
}
