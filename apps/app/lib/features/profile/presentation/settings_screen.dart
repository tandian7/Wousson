import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/providers.dart';
import '../../../app/theme/wousson_colors.dart';
import '../../../app/theme/wousson_theme.dart';
import '../../../core/i18n/l10n.dart';
import '../../../shared/widgets/wousson_button.dart';
import '../../../shared/widgets/wousson_card.dart';
import '../../../shared/widgets/wousson_text_field.dart';
import '../domain/settings_tab.dart';
import 'profile_panel.dart';
import 'settings/company_panel.dart';
import 'settings/language_panel.dart';
import 'settings/operations_panel.dart';
import 'settings/other_panels.dart';
import 'settings/security_panel.dart';

/// Parametres, organises en rubriques.
///
/// UNE ADRESSE PAR RUBRIQUE. `?tab=securite` ouvre la securite : le lien
/// se partage, se met en favori, et survit a un rechargement. La liste de
/// cartes qui precedait obligeait a rouvrir la bonne a chaque fois, et ne
/// se designait pas.
///
/// DEUX PRESENTATIONS, UN REGISTRE (ADR-007). Au-dela de 1000 px, la
/// colonne de rubriques reste visible a cote du panneau : on passe de
/// l'une a l'autre sans revenir en arriere. En dessous, la liste et le
/// panneau se succedent, faute de place pour les deux.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  /// Seuil propre a cet ecran, plus bas que celui de la sidebar : deux
  /// colonnes de reglages tiennent avant que la navigation ne tienne.
  static const double _twoColumns = 1000;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final access = ref.watch(accessProvider);
    final width = MediaQuery.sizeOf(context).width;

    // LE MENU DU PROFIL DECIDE DU CONTENU. La sidebar le porte au-dela de
    // 1200 px, et avec lui l'ecran Profil : la rubrique Profil n'a alors
    // plus lieu d'etre ici. En dessous, elle est le seul endroit ou
    // modifier son nom.
    final withSidebar = WoussonLayout.of(width) == WoussonLayout.desktop;
    final visible = SettingsTab.visibleTo(access, withSidebar: withSidebar);

    final requested = GoRouterState.of(context).uri.queryParameters['tab'];
    final wide = width >= _twoColumns;

    // Sur grand ecran une rubrique est toujours ouverte : un panneau vide
    // gaspillerait la moitie de l'ecran. Sur telephone, l'absence de `tab`
    // signifie « montre-moi la liste ».
    final selected = wide || requested != null
        ? SettingsTab.resolve(requested, access, withSidebar: withSidebar)
        : null;

    if (!wide) {
      if (selected == null) return _TabList(tabs: visible);

      // LE RETOUR EST CELUI DU TELEPHONE, pas un bouton dans la page.
      //
      // TOUTE LA NAVIGATION PASSE PAR `context.go`, qui REMPLACE l'ecran au
      // lieu de l'empiler : la pile ne contient qu'une page, et sans cette
      // interception le bouton retour d'Android quitterait l'application au
      // lieu de revenir a la liste des rubriques.
      //
      // `canPop: false` desactive aussi le balayage depuis le bord sur iOS,
      // ou il n'y a pas de bouton materiel. On y ressort par l'onglet
      // Compte, qui reste visible en bas de l'ecran.
      return PopScope<Object?>(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) {
          if (didPop) return;
          context.go('/parametres');
        },
        child: _Panel(tab: selected),
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        SizedBox(
          width: 280,
          child: _TabColumn(tabs: visible, selected: selected!),
        ),
        const VerticalDivider(width: 1, color: WoussonColors.border),
        Expanded(child: _Panel(tab: selected)),
      ],
    );
  }
}

/// La colonne de rubriques, sur grand ecran.
class _TabColumn extends StatelessWidget {
  const _TabColumn({required this.tabs, required this.selected});

  final List<SettingsTab> tabs;
  final SettingsTab selected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return ListView(
      padding: const EdgeInsets.all(WoussonSpacing.md),
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(
            WoussonSpacing.sm,
            WoussonSpacing.sm,
            WoussonSpacing.sm,
            WoussonSpacing.md,
          ),
          child: Text(
            context.l10n.settingsTitle,
            style: theme.textTheme.titleLarge,
          ),
        ),
        for (final tab in tabs)
          Padding(
            padding: const EdgeInsets.only(bottom: 2),
            child: Material(
              color: tab == selected
                  ? WoussonColors.bluePrimary
                  : Colors.transparent,
              borderRadius: WoussonRadius.controlBorder,
              child: InkWell(
                onTap: () => context.go('/parametres?tab=${tab.slug}'),
                borderRadius: WoussonRadius.controlBorder,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: WoussonSpacing.sm,
                    vertical: WoussonSpacing.sm + WoussonSpacing.xs,
                  ),
                  child: Row(
                    children: <Widget>[
                      Icon(
                        tab.icon,
                        size: 20,
                        color: tab == selected
                            ? WoussonColors.white
                            : WoussonColors.textMuted,
                      ),
                      const SizedBox(width: WoussonSpacing.sm),
                      Expanded(
                        child: Text(
                          tab.labelIn(context.l10n),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: tab == selected
                                ? WoussonColors.white
                                : WoussonColors.neutralInk,
                            fontWeight: tab == selected
                                ? FontWeight.w600
                                : FontWeight.w400,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// La liste des rubriques, sur telephone.
class _TabList extends StatelessWidget {
  const _TabList({required this.tabs});

  final List<SettingsTab> tabs;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return ListView(
      padding: const EdgeInsets.all(WoussonSpacing.lg),
      children: <Widget>[
        for (final tab in tabs)
          Padding(
            padding: const EdgeInsets.only(bottom: WoussonSpacing.md),
            child: WoussonCard(
              onTap: () => context.go('/parametres?tab=${tab.slug}'),
              child: Row(
                children: <Widget>[
                  Icon(tab.icon, color: WoussonColors.textMuted, size: 22),
                  const SizedBox(width: WoussonSpacing.md),
                  Expanded(
                    child: Text(
                      tab.labelIn(context.l10n),
                      style: theme.textTheme.bodyLarge,
                    ),
                  ),
                  const Icon(
                    Icons.chevron_right,
                    color: WoussonColors.textMuted,
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// Le panneau de la rubrique ouverte.
///
/// AUCUNE COMMANDE DE RETOUR. Sur telephone c'est le geste du systeme qui
/// ramene a la liste ; sur grand ecran la colonne des rubriques ne quitte
/// jamais l'ecran.
class _Panel extends StatelessWidget {
  const _Panel({required this.tab});

  final SettingsTab tab;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(WoussonSpacing.lg),
      children: <Widget>[
        ConstrainedBox(
          // Une ligne de formulaire trop large se lit mal : l'oeil perd
          // le lien entre le libelle et son champ.
          constraints: const BoxConstraints(maxWidth: 560),
          child: switch (tab) {
            SettingsTab.security => const SecurityPanel(),
            SettingsTab.notifications => const NotificationsPanel(),
            SettingsTab.language => const LanguagePanel(),
            SettingsTab.profile => const ProfilePanel(),
            SettingsTab.operations => const OperationsPanel(),
            SettingsTab.company => const CompanyPanel(),
            SettingsTab.billing => const BillingPanel(),
          },
        ),
      ],
    );
  }
}

/// Champ de saisie commun aux feuilles de reglage.
class SettingsField extends StatelessWidget {
  const SettingsField({
    required this.controller,
    required this.label,
    this.hint,
    this.obscure = false,
    this.enabled = true,
    super.key,
  });

  final TextEditingController controller;
  final String label;
  final String? hint;
  final bool obscure;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: WoussonSpacing.md),
      child: WoussonTextField(
        controller: controller,
        label: label,
        helper: hint,
        obscureText: obscure,
        enabled: enabled,
      ),
    );
  }
}

/// Bouton d'enregistrement commun aux feuilles de reglage.
class SettingsSaveButton extends StatelessWidget {
  const SettingsSaveButton({
    required this.label,
    required this.onPressed,
    required this.saving,
    super.key,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool saving;

  @override
  Widget build(BuildContext context) => WoussonButton.primary(
    label: label,
    // Un bouton encore cliquable pendant l'envoi produit des doublons.
    onPressed: saving ? null : onPressed,
    loading: saving,
    expanded: true,
  );
}
