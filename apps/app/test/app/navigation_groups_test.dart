import 'package:flutter_test/flutter_test.dart';
import 'package:wousson/app/shell/navigation_groups.dart';
import 'package:wousson/app/shell/navigation_layout.dart';
import 'package:wousson/app/shell/shell_routes.dart';
import 'package:wousson/core/permissions/access_control.dart';
import 'package:wousson/core/permissions/access_scope.dart';
import 'package:wousson/core/permissions/permissions.dart';
import 'package:wousson/core/permissions/roles.dart';

/// Proprietes de l'ADR-007.
///
/// La plus importante est la derniere : la sidebar ne doit pas devenir un
/// second systeme de navigation avec ses propres droits. Elle lit le meme
/// registre et applique le meme filtrage que la barre basse.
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

  final roles = <String, AccessControl>{
    for (final role in OrgRole.values) role.wireName: accessFor(role),
    'platform_admin': platformAccess,
  };

  group('Chaque entree pointe vers une route declaree', () {
    test('aucun lien mort dans la sidebar', () {
      // Un lien vers une route inconnue renverrait a l'accueil sans un mot.
      for (final group in NavigationGroups.all) {
        for (final entry in group.entries) {
          expect(
            routeForPath(entry.path),
            isNotNull,
            reason: '${entry.label} mene a ${entry.path}, route inconnue',
          );
        }
      }
    });

    test('une entree exige la meme permission que sa route', () {
      // Sinon l'entree s'afficherait et la redirection du routeur la
      // refuserait juste apres : l'utilisateur cliquerait et reviendrait a
      // l accueil, sans explication.
      for (final group in NavigationGroups.all) {
        for (final entry in group.entries) {
          expect(
            routeForPath(entry.path)!.permission,
            entry.permission,
            reason: 'divergence sur ${entry.path}',
          );
        }
      }
    });

    test('aucune entree n apparait deux fois', () {
      final paths = <String>[
        for (final group in NavigationGroups.all)
          for (final entry in group.entries) entry.path,
      ];

      expect(paths.toSet(), hasLength(paths.length), reason: '$paths');
    });
  });

  group('Un groupe vide ne s affiche pas', () {
    test('l agent terrain n a ni finances ni plateforme', () {
      final labels = groupsFor(
        accessFor(OrgRole.fieldAgent),
      ).map((g) => g.label).toList();

      expect(labels, isNot(contains('Finances')));
      expect(labels, isNot(contains('Plateforme')));
    });

    test('un client ne voit jamais le groupe Plateforme', () {
      for (final role in OrgRole.values) {
        expect(
          groupsFor(accessFor(role)).map((g) => g.label),
          isNot(contains('Plateforme')),
          reason: '${role.wireName} ne doit pas voir la console interne',
        );
      }
    });

    test('la plateforme ne voit aucun groupe d exploitation', () {
      // ADR-004 : creer des organisations n'ouvre aucune donnee metier.
      final labels = groupsFor(platformAccess).map((g) => g.label).toList();

      for (final absent in <String>['Cheptel', 'Production', 'Stocks']) {
        expect(labels, isNot(contains(absent)));
      }
      expect(labels, contains('Plateforme'));
    });

    test('aucun groupe affiche n est vide', () {
      for (final access in roles.values) {
        for (final group in groupsFor(access)) {
          expect(group.entries, isNotEmpty);
        }
      }
    });
  });

  group('La sidebar n accorde rien de plus que la matrice', () {
    // LA PROPRIETE QUI COMPTE. Sans elle, la navigation large deviendrait
    // un second systeme de permissions, avec ses propres oublis.
    for (final entry in roles.entries) {
      test('${entry.key} : chaque entree visible est autorisee', () {
        final access = entry.value;

        final unauthorized = <String>[
          for (final group in groupsFor(access))
            for (final item in group.entries)
              if (!access.can(item.permission)) '${item.label} (${item.path})',
        ];

        expect(unauthorized, isEmpty);
      });
    }

    test('un agent terrain n atteint aucun ecran financier', () {
      final paths = <String>[
        for (final group in groupsFor(accessFor(OrgRole.fieldAgent)))
          for (final item in group.entries) item.path,
      ];

      for (final forbidden in <String>[
        '/expenses',
        '/sales',
        '/receivables',
        '/margins',
        '/users',
        '/organizations',
      ]) {
        expect(paths, isNot(contains(forbidden)));
      }
    });

    test('le gestionnaire ne gere pas les utilisateurs', () {
      final paths = <String>[
        for (final group in groupsFor(accessFor(OrgRole.farmOperator)))
          for (final item in group.entries) item.path,
      ];

      expect(paths, isNot(contains('/users')));
      expect(paths, contains('/expenses'));
    });
  });

  group('Le compte n est pas une fonctionnalite metier', () {
    // « Parametres » et « Compte » figuraient parmi les domaines metier,
    // dans le groupe Pilotage. Ils apparaissaient donc dans « Autres
    // fonctionnalites » de chaque role, en doublon des sections que la
    // fiche Compte porte deja.
    //
    // Un reglage n'appartient a aucun metier : il vit dans le Compte, une
    // fois, et nulle part ailleurs.
    test('ni Compte ni Parametres ne sont declares comme domaine', () {
      final paths = <String>[
        for (final group in NavigationGroups.all)
          for (final item in group.entries) item.path,
      ];

      expect(paths, isNot(contains('/account')));
      expect(paths, isNot(contains('/account/settings')));
    });

    test('le compte reste pourtant atteignable par tout role', () {
      // Il vit dans la barre d'onglets, en derniere position, et dans les
      // sections communes de la fiche.
      for (final entry in roles.entries) {
        expect(
          tabsFor(entry.value).map((tab) => tab.path),
          contains('/account'),
          reason: '${entry.key} doit pouvoir se deconnecter',
        );
      }
    });
  });

  group('Aucun acces, aucune navigation', () {
    test('utilisateur non connecte', () {
      expect(groupsFor(const AccessControl.signedOut()), isEmpty);
    });

    test('membre suspendu', () {
      final suspended = AccessControl(
        AccessScope(
          userId: 'u',
          organizationId: 'org',
          role: OrgRole.farmManager,
          status: MemberStatus.suspended,
          farmIds: const <String>{'farm'},
        ),
      );

      expect(groupsFor(suspended), isEmpty);
    });
  });

  group('Coherence avec le reste du registre', () {
    test('toute route metier figure dans un groupe', () {
      // La sidebar est l'inventaire du produit : un ecran qui n'y figure
      // pas est atteignable seulement par URL, donc invisible.
      //
      // Les exceptions sont nommees, pas tolerees en silence.
      const reachableElsewhere = <String>{
        // Ecrans propres a une disposition de role, presentes autrement.
        '/activity', '/collection', '/mortality', '/feed', '/history',
        // Agregat du responsable sur telephone. Sur grand ecran il est
        // eclate en Depenses, Ventes, Creances et Marges : la place le
        // permet, et le detail vaut mieux qu'un resume.
        '/finance',
        // Contenu documentaire, atteint depuis la fiche Compte.
        '/guide', '/help', '/about', '/legal', '/release-notes',
        // Le compte et ses reglages ne sont pas des fonctionnalites
        // metier : ils n'appartiennent a aucun domaine et sont identiques
        // pour les quatre profils. Le compte est un onglet, les reglages
        // une section de sa fiche.
        '/account', '/account/settings',
      };

      final inGroups = <String>{
        for (final group in NavigationGroups.all)
          for (final entry in group.entries) entry.path,
      };

      final missing = shellRoutes
          .map((route) => route.path)
          .where((path) => !inGroups.contains(path))
          .where((path) => !reachableElsewhere.contains(path))
          .toList();

      expect(missing, isEmpty, reason: 'absentes de la sidebar : $missing');
    });

    test('les permissions employees existent toutes', () {
      for (final group in NavigationGroups.all) {
        for (final entry in group.entries) {
          expect(
            Permissions.all,
            contains(entry.permission),
            reason: '${entry.permission} est inconnue',
          );
        }
      }
    });
  });
}
