import 'package:flutter_test/flutter_test.dart';
import 'package:wousson/core/permissions/access_control.dart';
import 'package:wousson/core/permissions/access_scope.dart';
import 'package:wousson/core/permissions/permissions.dart';
import 'package:wousson/core/permissions/roles.dart';
import 'package:wousson/features/profile/domain/settings_tab.dart';

/// Les rubriques de la page Parametres.
///
/// CE QUI EST VERIFIE ICI, c'est que l'URL designe une rubrique et qu'un
/// slug abime ne laisse pas un ecran vide. Le reste, la mise en page,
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
  final gestionnaire = accessFor(OrgRole.farmOperator);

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
  // rubrique, jamais un panneau vide.
  test('un slug inconnu ou absent retombe sur la première rubrique', () {
    expect(
      SettingsTab.resolve(null, manager, withSidebar: true),
      SettingsTab.billing,
    );
    expect(
      SettingsTab.resolve('', manager, withSidebar: true),
      SettingsTab.billing,
    );
    expect(
      SettingsTab.resolve('rubrique-disparue', manager, withSidebar: true),
      SettingsTab.billing,
    );
  });

  // LES REGLAGES D'EXPLOITATION SONT UNE DECISION, PAS UNE EXECUTION.
  // `organizations.settings` decide de la fenetre de saisie et du delai
  // avant retard : le gestionnaire les applique, il ne les fixe pas.
  test('l’exploitation est réservée au responsable', () {
    expect(manager.can(Permissions.organizationsSettings), isTrue);
    expect(gestionnaire.can(Permissions.organizationsSettings), isFalse);

    expect(
      SettingsTab.visibleTo(manager, withSidebar: true),
      contains(SettingsTab.operations),
    );
    expect(
      SettingsTab.visibleTo(gestionnaire, withSidebar: true),
      isNot(contains(SettingsTab.operations)),
    );
  });

  // LE FILTRE NE SE CONTOURNE PAS PAR L'URL. Sans ce controle,
  // `/parametres?tab=exploitation` ouvrirait au gestionnaire une rubrique
  // que sa colonne ne lui propose pas. Le serveur refuserait, mais l'ecran
  // ne doit pas ouvrir un panneau qui repondra par une erreur.
  test('un slug interdit ne s’ouvre pas parce qu’il est tape', () {
    expect(
      SettingsTab.resolve(
        SettingsTab.operations.slug,
        gestionnaire,
        withSidebar: true,
      ),
      isNot(SettingsTab.operations),
    );
    expect(
      SettingsTab.resolve(
        SettingsTab.operations.slug,
        gestionnaire,
        withSidebar: true,
      ),
      SettingsTab.security,
    );
  });

  // LA FACTURATION SUIT `billing.pay` : le responsable seul. Le gestionnaire
  // garde `billing.read` (la banniere lui dit de prevenir son responsable),
  // mais ne voit pas la rubrique.
  //
  // Ce test avait un role sans `billing.read` a lui opposer : l'agent
  // terrain, retire par l'ADR-020. C'est `operations`, ci-dessus, qui porte
  // desormais la preuve qu'une rubrique sans permission disparait.
  test('la facturation demande billing.pay : le responsable seul', () {
    expect(manager.can(Permissions.billingPay), isTrue);
    expect(
      SettingsTab.visibleTo(manager, withSidebar: true),
      contains(SettingsTab.billing),
    );

    expect(gestionnaire.can(Permissions.billingRead), isTrue);
    expect(gestionnaire.can(Permissions.billingPay), isFalse);
    expect(
      SettingsTab.visibleTo(gestionnaire, withSidebar: true),
      isNot(contains(SettingsTab.billing)),
    );
    expect(
      SettingsTab.resolve('facturation', gestionnaire, withSidebar: true),
      isNot(SettingsTab.billing),
    );
  });

  // ===================================================================
  // LA LARGEUR DECIDE (ADR-007), et c'est la seule difference entre les
  // deux listes de rubriques.
  // ===================================================================

  test('la rubrique Profil n’existe que sans sidebar', () {
    expect(
      SettingsTab.visibleTo(manager, withSidebar: false),
      contains(SettingsTab.profile),
    );
    expect(
      SettingsTab.visibleTo(manager, withSidebar: true),
      isNot(contains(SettingsTab.profile)),
    );
  });

  // LE RESPONSABLE OUVRE PARAMETRES SUR SON ABONNEMENT. Les autres, sur
  // telephone, sur leur profil : c'est le seul endroit ou modifier son
  // nom, l'onglet Compte n'en montre qu'une fiche en lecture.
  test('sans sidebar, l’abonnement puis le profil viennent en premier', () {
    expect(
      SettingsTab.visibleTo(manager, withSidebar: false).take(2),
      <SettingsTab>[SettingsTab.billing, SettingsTab.profile],
    );
    expect(
      SettingsTab.resolve(null, manager, withSidebar: false),
      SettingsTab.billing,
    );
    expect(
      SettingsTab.resolve(null, gestionnaire, withSidebar: false),
      SettingsTab.profile,
    );
    expect(
      SettingsTab.resolve(null, gestionnaire, withSidebar: true),
      SettingsTab.security,
    );
  });

  // UN LIEN PARTAGE D UN TELEPHONE VERS UN ORDINATEUR ne doit pas tomber
  // dans le vide : `?tab=profil` ouvre alors la premiere rubrique
  // disponible, pas un panneau que la disposition ne porte pas.
  test('sur grand écran, ?tab=profil retombe sur la première rubrique', () {
    expect(
      SettingsTab.resolve('profil', manager, withSidebar: true),
      SettingsTab.billing,
    );
  });

  test('chaque rôle garde au moins une rubrique aux deux dispositions', () {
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
