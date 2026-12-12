import 'package:flutter/material.dart';

import '../../../core/i18n/l10n.dart';
import '../../../core/permissions/access_control.dart';
import '../../../core/permissions/permissions.dart';

/// Les rubriques de la page Parametres.
///
/// UN SEUL REGISTRE. La colonne de navigation, le panneau affiche et le
/// parametre `?tab=` de l'URL lisent cette liste. Ajouter une rubrique,
/// c'est ajouter une valeur ; rien d'autre a synchroniser.
///
/// LE SLUG EST DANS L'URL. Il se partage, se met en favori, et survit a un
/// rechargement : `/parametres?tab=securite` ouvre la securite, pas la
/// premiere rubrique.
enum SettingsTab {
  // EN TÊTE : le responsable ouvre Paramètres sur son abonnement.
  billing(
    'abonnement',
    Icons.credit_card_outlined,
    permission: Permissions.billingPay,
  ),
  profile('profil', Icons.person_outline, hiddenWithSidebar: true),
  security('securite', Icons.lock_outline),
  notifications('notifications', Icons.notifications_outlined),
  language('langue', Icons.translate_outlined),
  operations(
    'exploitation',
    Icons.tune_outlined,
    permission: Permissions.organizationsSettings,
  ),
  company(
    'entreprise',
    Icons.business_outlined,
    permission: Permissions.organizationsSettings,
  );

  const SettingsTab(
    this.slug,
    this.icon, {
    this.permission,
    this.hiddenWithSidebar = false,
  });

  /// Valeur de `?tab=` dans l'URL.
  final String slug;

  /// Le nom de la rubrique dans la langue active.
  String labelIn(AppLocalizations l10n) => switch (this) {
    SettingsTab.profile => l10n.settingsTabProfile,
    SettingsTab.security => l10n.settingsTabSecurity,
    SettingsTab.notifications => l10n.settingsTabNotifications,
    SettingsTab.language => l10n.settingsTabLanguage,
    SettingsTab.operations => l10n.settingsTabOperations,
    SettingsTab.company => l10n.settingsTabCompany,
    SettingsTab.billing => l10n.settingsTabBilling,
  };

  final IconData icon;

  /// `null` quand la rubrique s'ouvre a tout le monde.
  ///
  /// L'ABONNEMENT EN PORTE UNE : `billing.pay`, le responsable seul. Le
  /// gestionnaire ne voit pas l'abonnement ; l'equipe Wousson a sa propre
  /// console `/subscriptions`.
  final String? permission;

  /// Vraie pour la seule rubrique Profil.
  ///
  /// DEUX PRESENTATIONS, UN REGISTRE (ADR-007). Sur grand ecran le profil
  /// a son propre ecran, que le menu du profil designe : le remettre dans
  /// les Parametres ferait deux portes vers la meme piece. Sur telephone
  /// il n'y a pas de menu, et l'onglet Compte s'ouvre sur une fiche en
  /// lecture : les Parametres sont alors le seul endroit ou modifier son
  /// nom.
  final bool hiddenWithSidebar;

  bool isVisibleTo(AccessControl access, {required bool withSidebar}) =>
      (permission == null || access.can(permission!)) &&
      !(hiddenWithSidebar && withSidebar);

  /// La rubrique designee par `?tab=`, ou la premiere accessible.
  ///
  /// UN SLUG INCONNU NE CASSE RIEN : un lien vieilli ou mal recopie ouvre
  /// la premiere rubrique plutot qu'un ecran vide.
  static SettingsTab resolve(
    String? slug,
    AccessControl access, {
    required bool withSidebar,
  }) {
    for (final tab in values) {
      if (tab.slug == slug &&
          tab.isVisibleTo(access, withSidebar: withSidebar)) {
        return tab;
      }
    }
    return visibleTo(access, withSidebar: withSidebar).first;
  }

  static List<SettingsTab> visibleTo(
    AccessControl access, {
    required bool withSidebar,
  }) => values
      .where((tab) => tab.isVisibleTo(access, withSidebar: withSidebar))
      .toList(growable: false);
}
