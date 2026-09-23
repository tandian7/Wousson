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
      duties: role == OrgRole.farmOperator
          ? MemberDuty.values.toSet()
          : const <MemberDuty>{},
      status: MemberStatus.active,
      farmIds: const <String>{'farm'},
    ),
  );

  const platformAccess = AccessControl(AccessScope.platform(userId: 'staff'));

  final roles = <String, AccessControl>{
    for (final role in OrgRole.values) role.wireName: accessFor(role),
    'platform_admin': platformAccess,
  };

  group('Chaque entrée pointe vers une route déclarée', () {
    test('aucun lien mort dans la sidebar', () {
      // Un lien vers une route inconnue renverrait a l'accueil sans un mot.
      for (final group in NavigationGroups.all) {
        for (final entry in group.entries) {
          expect(
            routeForPath(entry.path),
            isNotNull,
            reason: '${entry.label} mène à ${entry.path}, route inconnue',
          );
        }
      }
    });

    test('une entrée visible mène toujours à une route autorisée', () {
      // IMPLICATION, PAS EGALITE. Voir le meme controle dans
      // `navigation_layout_test.dart` : l'entree qui s'affiche puis rebondit
      // n'existe que si elle est PLUS PERMISSIVE que sa route. Une entree
      // plus stricte est legitime, « Ventes » designe le geste de vendre
      // dans un menu, quand la route porte l'historique que le responsable
      // consulte.
      for (final role in OrgRole.values) {
        final access = accessFor(role);
        for (final group in NavigationGroups.all) {
          for (final entry in group.entries) {
            if (!access.can(entry.permission)) continue;
            expect(
              access.can(routeForPath(entry.path)!.permission),
              isTrue,
              reason:
                  '${role.wireName} voit ${entry.label} mais la route '
                  '${entry.path} lui serait refusée',
            );
          }
        }
      }
    });

    test('aucune entrée n’apparaît deux fois', () {
      final paths = <String>[
        for (final group in NavigationGroups.all)
          for (final entry in group.entries) entry.path,
      ];

      expect(paths.toSet(), hasLength(paths.length), reason: '$paths');
    });
  });

  group('Un groupe vide ne s’affiche pas', () {
    test('le gestionnaire n’a pas de groupe Plateforme', () {
      final labels = groupsFor(
        accessFor(OrgRole.farmOperator),
      ).map((g) => g.label).toList();

      expect(labels, contains(NavLabel.finances));
      expect(labels, isNot(contains(NavLabel.platform)));
    });

    test('un client ne voit jamais le groupe Plateforme', () {
      for (final role in OrgRole.values) {
        expect(
          groupsFor(accessFor(role)).map((g) => g.label),
          isNot(contains(NavLabel.platform)),
          reason: '${role.wireName} ne doit pas voir la console interne',
        );
      }
    });

    test('la plateforme ne voit aucun groupe d’exploitation', () {
      // ADR-004 : creer des organisations n'ouvre aucune donnee metier.
      final labels = groupsFor(platformAccess).map((g) => g.label).toList();

      for (final absent in <NavLabel>[
        NavLabel.livestock,
        NavLabel.production,
        NavLabel.stock,
      ]) {
        expect(labels, isNot(contains(absent)));
      }
      expect(labels, contains(NavLabel.platform));
    });

    test('aucun groupe affiche n’est vide', () {
      for (final access in roles.values) {
        for (final group in groupsFor(access)) {
          expect(group.entries, isNotEmpty);
        }
      }
    });
  });

  group('La sidebar n’accorde rien de plus que la matrice', () {
    // LA PROPRIETE QUI COMPTE. Sans elle, la navigation large deviendrait
    // un second systeme de permissions, avec ses propres oublis.
    for (final entry in roles.entries) {
      test('${entry.key} : chaque entrée visible est autorisée', () {
        final access = entry.value;

        final unauthorized = <String>[
          for (final group in groupsFor(access))
            for (final item in group.entries)
              if (!access.can(item.permission)) '${item.label} (${item.path})',
        ];

        expect(unauthorized, isEmpty);
      });
    }

    test('un gestionnaire n’atteint ni la structure ni les synthèses', () {
      final paths = <String>[
        for (final group in groupsFor(accessFor(OrgRole.farmOperator)))
          for (final item in group.entries) item.path,
      ];

      for (final forbidden in <String>[
        '/margins',
        '/bilan',
        '/farms',
        '/organizations',
      ]) {
        expect(paths, isNot(contains(forbidden)));
      }
    });

    test('le gestionnaire ne gère pas les utilisateurs', () {
      final paths = <String>[
        for (final group in groupsFor(accessFor(OrgRole.farmOperator)))
          for (final item in group.entries) item.path,
      ];

      expect(paths, isNot(contains('/users')));
      expect(paths, contains('/expenses'));
    });
  });

  group('Le compte n’est pas une fonctionnalité métier', () {
    // « Parametres » et « Compte » figuraient parmi les domaines metier,
    // dans le groupe Pilotage. Ils apparaissaient donc dans « Autres
    // fonctionnalites » de chaque role, en doublon des sections que la
    // fiche Compte porte deja.
    //
    // Un reglage n'appartient a aucun metier : il vit dans le Compte, une
    // fois, et nulle part ailleurs.
    test('ni Compte ni Paramètres ne sont déclarés comme domaine', () {
      final paths = <String>[
        for (final group in NavigationGroups.all)
          for (final item in group.entries) item.path,
      ];

      expect(paths, isNot(contains('/account')));
      expect(paths, isNot(contains('/parametres')));
    });

    test('le compte reste pourtant atteignable par tout rôle', () {
      // Il vit dans la barre d'onglets, en derniere position, et dans les
      // sections communes de la fiche.
      for (final entry in roles.entries) {
        expect(
          tabsFor(entry.value).map((tab) => tab.path),
          contains('/account'),
          reason: '${entry.key} doit pouvoir se déconnecter',
        );
      }
    });
  });

  group('Aucun accès, aucune navigation', () {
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
    test('toute route métier figure dans un groupe', () {
      // La sidebar est l'inventaire du produit : un ecran qui n'y figure
      // pas est atteignable seulement par URL, donc invisible.
      //
      // Les exceptions sont nommees, pas tolerees en silence.
      const reachableElsewhere = <String>{
        // Ecrans propres a une disposition de role, presentes autrement.
        '/collection', '/mortality', '/feed', '/history',
        // Agregat du responsable sur telephone. Sur grand ecran il est
        // eclate en Depenses, Ventes, Creances et Marges : la place le
        // permet, et le detail vaut mieux qu'un resume.
        '/finance',
        // Le compte et ses reglages ne sont pas des fonctionnalites
        // metier : ils n'appartiennent a aucun domaine et sont identiques
        // pour les quatre profils. Le compte est un onglet, les reglages
        // une section de sa fiche.
        '/account', '/parametres',
        // Les alertes s'ouvrent par la cloche de la barre haute, presente
        // sur chaque ecran et aux deux dispositions. Leur donner en plus
        // une ligne de menu ferait deux portes vers la meme piece.
        '/notifications',
        // Le reglement de l'abonnement s'ouvre depuis Parametres >
        // Facturation, ou le responsable lit deja l'etat de son compte.
        //
        // PAS UN ONGLET, ET PAS UNE LIGNE DU MENU COMPTE. Un onglet
        // prendrait une des quatre places de l'ADR-005 pour un geste qui
        // revient une fois par mois ; et `AccountSections` n'est pas
        // filtre par permission, l'entree apparaitrait au gestionnaire,
        // qui n'a pas `billing.pay` et tomberait sur un refus.
        '/subscription',
      };

      final inGroups = <String>{
        for (final group in NavigationGroups.all)
          for (final entry in group.entries) entry.path,
      };

      final missing = shellRoutes
          .map((route) => route.path)
          // Une fiche de detail s'ouvre depuis sa liste, pas depuis un
          // menu : on ne met pas une entree par client dans une barre.
          .where((path) => !path.contains(':'))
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
