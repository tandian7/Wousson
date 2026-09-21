import 'package:flutter_test/flutter_test.dart';
import 'package:wousson/app/shell/navigation_groups.dart';
import 'package:wousson/app/shell/navigation_layout.dart';
import 'package:wousson/app/shell/shell_routes.dart';
import 'package:wousson/app/shell/web_sidebar.dart';
import 'package:wousson/core/permissions/access_control.dart';
import 'package:wousson/core/permissions/access_scope.dart';
import 'package:wousson/core/permissions/roles.dart';

/// Le grand ecran atteint tout ce que le telephone atteint.
///
/// CE TEST EXISTE PARCE QUE LE COMPTE MANQUAIT ENTIEREMENT. La sidebar ne
/// montrait que les groupes metier : profil, parametres, guide, aide,
/// mentions legales et notes de plateforme n'y figuraient pas -- et la
/// deconnexion non plus, alors que l'ADR-005 en fait le SEUL chemin de
/// sortie du produit. Un utilisateur sur navigateur ne pouvait pas se
/// deconnecter, et rien ne le signalait.
///
/// La promesse de `docs/architecture.md` -- « le metier reste identique
/// quelle que soit la taille d'ecran, seule l'UI change » -- se verifie
/// donc dans les deux sens.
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

  const platformAccess = AccessControl(AccessScope.platform(userId: 'staff'));

  /// Tout ce qu'un role atteint depuis la barre basse et sa fiche Compte.
  Set<String> onPhone(AccessControl access) => <String>{
    for (final tab in tabsFor(access)) tab.path,
    for (final extra in extrasFor(access)) extra.path,
    for (final section in AccountSections.all) section.path,
  };

  /// Tout ce qu'un role atteint sur grand ecran.
  ///
  /// LA SIDEBAR N'EST PAS LE SEUL CHEMIN, exactement comme la barre basse
  /// n'est pas le seul chemin sur telephone. Elle porte les domaines
  /// metier, les trois reglages courants et « Mon profil » ; « A propos »
  /// et « Informations legales » se lisent depuis la fiche profil, ou ils
  /// vivent aussi sur telephone.
  ///
  /// Six lignes de barre pour trois qu'on ouvre allongeaient la barre plus
  /// que le produit. Ce qui compte est qu'aucun ecran ne soit PERDU, pas
  /// que tout soit au premier niveau.
  Set<String> onWide(AccessControl access) => <String>{
    ...sidebarPathsFor(access),
    // Atteints depuis « Mon profil », qui est dans la barre.
    for (final section in AccountSections.all) section.path,
  };

  group('Rien ne manque sur grand écran', () {
    for (final role in OrgRole.values) {
      test(role.wireName, () {
        final access = accessFor(role);
        final manquants = onPhone(access).difference(onWide(access));

        expect(
          manquants,
          isEmpty,
          reason:
              'ces écrans sont atteignables sur téléphone et pas sur '
              'navigateur : $manquants',
        );
      });
    }

    test('platform_admin', () {
      final manquants = onPhone(
        platformAccess,
      ).difference(onWide(platformAccess));
      expect(manquants, isEmpty, reason: 'manquants : $manquants');
    });
  });

  group('Le compte est atteignable, donc la déconnexion aussi', () {
    // La deconnexion vit sur la fiche Compte, et nulle part ailleurs
    // (ADR-005). Sans `/account` dans la sidebar, il n'y a aucune sortie.
    for (final role in OrgRole.values) {
      test(role.wireName, () {
        expect(onWide(accessFor(role)), contains('/account'));
      });
    }

    test('platform_admin', () {
      expect(onWide(platformAccess), contains('/account'));
    });
  });

  test('la sidebar ne propose rien que la matrice refusé', () {
    // La reciproque : elle lit le meme registre et applique le meme
    // filtrage que la barre basse. Il n'y a pas de droits « Web ».
    for (final role in OrgRole.values) {
      final access = accessFor(role);
      for (final path in sidebarPathsFor(access)) {
        final route = routeForPath(path);
        expect(route, isNotNull, reason: '$path : route inconnue');
        expect(
          access.can(route!.permission),
          isTrue,
          reason: '$path exige ${route.permission}, non accorde',
        );
      }
    }
  });

  test('la barre ne garde que le métier', () {
    // Parametres, aide et legal ont quitte la barre pour le menu du
    // profil : huit lignes pour des pages qu'on ouvre rarement.
    final access = accessFor(OrgRole.farmManager);
    final barre = sidebarPathsFor(access);

    for (final parti in <String>['/about', '/legal', '/help', '/guide']) {
      expect(
        barre,
        isNot(contains(parti)),
        reason: '$parti ouvre le site, aucun chemin ne lui correspond',
      );
    }

    // Parametres reste ATTEIGNABLE, par le menu. Le retirer de la barre
    // sans cela en ferait un ecran perdu.
    expect(
      barre,
      contains('/parametres'),
      reason: 'le menu du profil y mène en un clic',
    );
  });

  test('le profil ferme la barre', () {
    // Dernier, apres un filet : c'est le seul repere qui ne parle pas du
    // metier.
    expect(sidebarProfileEntry.path, '/account');
    expect(sidebarProfileEntry.label, 'Mon profil');
  });
}
