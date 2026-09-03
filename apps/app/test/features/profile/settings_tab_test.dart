import 'package:flutter_test/flutter_test.dart';
import 'package:wousson/core/permissions/access_control.dart';
import 'package:wousson/core/permissions/access_scope.dart';
import 'package:wousson/core/permissions/permissions.dart';
import 'package:wousson/core/permissions/roles.dart';
import 'package:wousson/features/profile/domain/settings_tab.dart';

/// Les rubriques de la page Parametres.
///
/// CE QUI EST VERIFIE ICI, c'est que l'URL designe une rubrique et qu'un
/// slug abime ne laisse pas un ecran vide. Le reste -- la mise en page --
/// se voit a l'oeil ; ceci ne se voit pas.
void main() {
  AccessControl accessFor(OrgRole role) => AccessControl(
    AccessScope(
      userId: 'u',
      organizationId: 'org',
      role: role,
      status: MemberStatus.active,
      farmIds: const <String>{'farm'},
    ),
  );

  final manager = accessFor(OrgRole.farmManager);
  final agent = accessFor(OrgRole.fieldAgent);

  test('chaque slug est unique et tient dans une URL', () {
    final slugs = SettingsTab.values.map((tab) => tab.slug).toList();

    expect(slugs.toSet(), hasLength(slugs.length));
    for (final slug in slugs) {
      expect(
        slug,
        matches(RegExp(r'^[a-z]+$')),
        reason: '"$slug" doit passer dans une URL sans encodage',
      );
    }
  });

  test('le slug ouvre sa rubrique', () {
    for (final tab in SettingsTab.visibleTo(manager, withSidebar: true)) {
      expect(SettingsTab.resolve(tab.slug, manager, withSidebar: true), tab);
    }
  });

  // UN LIEN ABIME NE CASSE RIEN. Un `?tab=` mal recopie, ou une rubrique
  // renommee depuis qu'un favori a ete pose, doit ouvrir la premiere
  // rubrique -- jamais un panneau vide.
  test('un slug inconnu ou absent retombe sur la premiere rubrique', () {
    expect(
      SettingsTab.resolve(null, manager, withSidebar: true),
      SettingsTab.security,
    );
    expect(
      SettingsTab.resolve('', manager, withSidebar: true),
      SettingsTab.security,
    );
    expect(
      SettingsTab.resolve('rubrique-disparue', manager, withSidebar: true),
      SettingsTab.security,
    );
  });

  // LES REGLAGES D'EXPLOITATION SONT UNE DECISION, PAS UNE EXECUTION.
  // `organizations.settings` decide de la fenetre de saisie et du delai
  // avant retard : le gestionnaire les applique, il ne les fixe pas.
  test('l exploitation est reservee au responsable', () {
    expect(manager.can(Permissions.organizationsSettings), isTrue);
    expect(agent.can(Permissions.organizationsSettings), isFalse);

    expect(
      SettingsTab.visibleTo(manager, withSidebar: true),
      contains(SettingsTab.operations),
    );
    expect(
      SettingsTab.visibleTo(agent, withSidebar: true),
      isNot(contains(SettingsTab.operations)),
    );
  });

  // ELLE NE SE CONTOURNE PAS PAR L'URL, comme la facturation. Le serveur
  // refuserait, mais l'ecran ne doit pas ouvrir un panneau qui repondra
  // par une erreur.
  test('un agent ne l ouvre pas en tapant son adresse', () {
    expect(
      SettingsTab.resolve(
        SettingsTab.operations.slug,
        agent,
        withSidebar: true,
      ),
      isNot(SettingsTab.operations),
    );
  });

  test('la facturation demande billing.read', () {
    expect(manager.can(Permissions.billingRead), isTrue);
    expect(agent.can(Permissions.billingRead), isFalse);

    expect(
      SettingsTab.visibleTo(manager, withSidebar: true),
      contains(SettingsTab.billing),
    );
    expect(
      SettingsTab.visibleTo(agent, withSidebar: true),
      isNot(contains(SettingsTab.billing)),
    );
  });

  // LE FILTRE NE SE CONTOURNE PAS PAR L'URL. Sans ce controle,
  // `/parametres?tab=facturation` ouvrirait a un agent de terrain une
  // rubrique que sa colonne ne lui propose pas.
  test('un slug interdit ne s ouvre pas parce qu il est tape', () {
    expect(
      SettingsTab.resolve(SettingsTab.billing.slug, agent, withSidebar: true),
      isNot(SettingsTab.billing),
    );
    expect(
      SettingsTab.resolve(SettingsTab.billing.slug, agent, withSidebar: true),
      SettingsTab.security,
    );
  });

  // ===================================================================
  // LA LARGEUR DECIDE (ADR-007), et c'est la seule difference entre les
  // deux listes de rubriques.
  // ===================================================================

  test('la rubrique Profil n existe que sans sidebar', () {
    expect(
      SettingsTab.visibleTo(manager, withSidebar: false),
      contains(SettingsTab.profile),
    );
    expect(
      SettingsTab.visibleTo(manager, withSidebar: true),
      isNot(contains(SettingsTab.profile)),
    );
  });

  // SUR TELEPHONE, LES PARAMETRES S OUVRENT SUR LE PROFIL. C'est le seul
  // endroit ou modifier son nom : l'onglet Compte n'en montre qu'une
  // fiche en lecture, et il n'y a pas de menu du profil.
  test('sans sidebar, le profil vient en premier', () {
    expect(
      SettingsTab.visibleTo(manager, withSidebar: false).first,
      SettingsTab.profile,
    );
    expect(
      SettingsTab.resolve(null, manager, withSidebar: false),
      SettingsTab.profile,
    );
  });

  // UN LIEN PARTAGE D UN TELEPHONE VERS UN ORDINATEUR ne doit pas tomber
  // dans le vide : `?tab=profil` ouvre alors la premiere rubrique
  // disponible, pas un panneau que la disposition ne porte pas.
  test('sur grand ecran, ?tab=profil retombe sur la securite', () {
    expect(
      SettingsTab.resolve('profil', manager, withSidebar: true),
      SettingsTab.security,
    );
  });

  test('chaque role garde au moins une rubrique aux deux dispositions', () {
    for (final role in OrgRole.values) {
      for (final withSidebar in <bool>[true, false]) {
        expect(
          SettingsTab.visibleTo(accessFor(role), withSidebar: withSidebar),
          isNotEmpty,
          reason: '${role.wireName} arriverait sur une page vide',
        );
      }
    }
  });
}
