import 'package:flutter/material.dart';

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
  profile(
    'profil',
    'Mon profil',
    Icons.person_outline,
    hiddenWithSidebar: true,
  ),
  security('securite', 'Securite', Icons.lock_outline),
  notifications('notifications', 'Notifications', Icons.notifications_outlined),
  operations(
    'exploitation',
    'Exploitation',
    Icons.tune_outlined,
    permission: Permissions.organizationsSettings,
  ),
  billing(
    'facturation',
    'Facturation',
    Icons.credit_card_outlined,
    permission: Permissions.billingRead,
  );

  const SettingsTab(
    this.slug,
    this.label,
    this.icon, {
    this.permission,
    this.hiddenWithSidebar = false,
  });

  /// Valeur de `?tab=` dans l'URL.
  final String slug;

  final String label;

  final IconData icon;

  /// `null` quand la rubrique s'ouvre a tout le monde.
  ///
  /// SEULE LA FACTURATION EN PORTE UNE. Un agent de terrain n'a rien a
  /// faire dans l'abonnement de son organisation, et le lui montrer en
  /// lecture seule ne l'informerait de rien d'utile.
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
