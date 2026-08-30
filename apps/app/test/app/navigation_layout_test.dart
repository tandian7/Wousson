import 'package:flutter_test/flutter_test.dart';
import 'package:wousson/app/shell/navigation_groups.dart';
import 'package:wousson/app/shell/navigation_layout.dart';
import 'package:wousson/app/shell/shell_routes.dart';
import 'package:wousson/core/permissions/access_control.dart';
import 'package:wousson/core/permissions/access_scope.dart';
import 'package:wousson/core/permissions/permissions.dart';
import 'package:wousson/core/permissions/roles.dart';

/// Proprietes de l'ADR-005, verifiees plutot que relues.
///
/// La deuxieme est la plus importante : c'est elle qui empeche la
/// disposition des onglets et la matrice de permissions de diverger en
/// silence, comme le fait deja `permission-parity.mjs` entre Dart et
/// PostgreSQL.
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

  group('Nombre d onglets par role', () {
    // Quatre ou cinq, selon ce que le travail quotidien du role exige. Ce
    // qu'il fait rarement descend dans « Autres fonctionnalites ».
    const expected = <String, int>{
      'field_agent': 4,
      'farm_operator': 5,
      'farm_manager': 4,
      'platform_admin': 4,
    };

    for (final role in OrgRole.values) {
      test('${role.wireName} : ${expected[role.wireName]} onglets', () {
        expect(tabsFor(accessFor(role)), hasLength(expected[role.wireName]));
      });
    }

    test('platform_admin : 4 onglets', () {
      expect(tabsFor(platformAccess), hasLength(4));
    });

    test('jamais plus de cinq, une barre de telephone n en tient pas plus', () {
      for (final tabs in NavigationLayouts.byRole.values) {
        expect(tabs.length, lessThanOrEqualTo(5));
      }
    });
  });

  group('Les libelles d onglet tiennent dans une barre', () {
    // Le rail compact d'une tablette est le point le plus etroit de
    // l'application : environ dix caracteres avant coupure. Au-dela, le
    // libelle deborde ou se tronque, et l'utilisateur lit « Organisat… ».
    //
    // La contrainte ne vaut QUE pour les onglets. « Utilisateurs et
    // invitations » fait vingt-sept caracteres et se porte tres bien : c'est
    // une ligne de liste sur la fiche Compte, pas une case de barre.
    const maxTabLabel = 10;

    for (final entry in NavigationLayouts.byRole.entries) {
      test(entry.key, () {
        final tooLong = entry.value
            .where((tab) => tab.label.length > maxTabLabel)
            .map((tab) => '${tab.label} (${tab.label.length})')
            .toList();

        expect(
          tooLong,
          isEmpty,
          reason:
              'un libelle d onglet tient en un mot court. Au-dela de '
              '$maxTabLabel caracteres, raccourcir le mot — pas elargir la '
              'barre : c est le telephone qui commande, pas l inverse',
        );
      });
    }

    test('les entrees de la fiche Compte ne sont pas contraintes', () {
      // Verifie que la regle ci-dessus ne s'est pas etendue par accident au
      // reste : ces libelles ont le droit d etre explicites.
      final labels = <String>[
        for (final entry in AccountSections.all) entry.label,
      ];

      expect(labels.any((l) => l.length > maxTabLabel), isTrue);
    });
  });

  group('Retire de la barre n est pas retire des droits', () {
    // Le point le plus important de ce fichier. Chacun de ces ecrans a
    // quitte une barre de navigation. Aucun n'a quitte la matrice de
    // permissions, et PostgreSQL continue de les autoriser.
    //
    // Si un nettoyage futur « alignait » la matrice sur la barre, il
    // retirerait un droit reel sans que rien ne le signale. Ce test est la
    // pour que ce nettoyage echoue.
    final cases = <(String, AccessControl, String, String)>[
      ('platform_admin', platformAccess, '/users', Permissions.usersManage),
      ('platform_admin', platformAccess, '/farms', Permissions.farmsCreate),
      (
        'farm_manager',
        accessFor(OrgRole.farmManager),
        '/livestock',
        Permissions.livestockRead,
      ),
      (
        'field_agent',
        accessFor(OrgRole.fieldAgent),
        '/livestock',
        Permissions.livestockRead,
      ),
      (
        'field_agent',
        accessFor(OrgRole.fieldAgent),
        '/mortality',
        Permissions.livestockMortalityCreate,
      ),
    ];

    for (final (role, access, path, permission) in cases) {
      test('$role garde $permission pour $path', () {
        expect(
          tabsFor(access).map((t) => t.path),
          isNot(contains(path)),
          reason: 'cet ecran ne doit pas etre un onglet',
        );
        expect(access.can(permission), isTrue);
        expect(extrasFor(access).map((t) => t.path), contains(path));
        expect(routeForPath(path), isNotNull);
      });
    }
  });

  group('Aucune disposition ne promet ce que la matrice refuse', () {
    // Si un onglet exigeait une permission absente de la matrice du role,
    // il disparaitrait du filtrage : la disposition afficherait quatre
    // onglets au lieu de cinq, et le role perdrait silencieusement une
    // fonction. Ce test attrape l'ecart des deux cotes a la fois.
    for (final entry in NavigationLayouts.byRole.entries) {
      test('${entry.key} : chaque onglet est couvert par une permission', () {
        final granted = entry.key == 'platform_admin'
            ? PermissionMatrix.forPlatformAdmin
            : PermissionMatrix.forOrgRole(
                OrgRole.values.firstWhere((r) => r.wireName == entry.key),
              );

        final orphans = entry.value
            .where((tab) => !granted.contains(tab.permission))
            .map((tab) => '${tab.label} (${tab.permission})')
            .toList();

        expect(
          orphans,
          isEmpty,
          reason:
              'ces onglets meneraient a un ecran refuse par PostgreSQL, ou '
              'disparaitraient sans que personne le remarque',
        );
      });
    }
  });

  group('Le compte est toujours le dernier onglet', () {
    // Le seul repere commun entre un ouvrier et un proprietaire.
    for (final role in OrgRole.values) {
      test(role.wireName, () {
        final tabs = tabsFor(accessFor(role));
        expect(tabs.last.path, '/account');
        expect(tabs.last.label, 'Compte');
      });
    }

    test("l equipe plateforme l'a aussi", () {
      // Elle n'a pas d'onglet Utilisateurs, mais elle a bien un Compte :
      // c'est son seul chemin de deconnexion depuis que le menu de la
      // barre haute a ete supprime.
      expect(tabsFor(platformAccess).last.path, '/account');
    });
  });

  group('Coherence avec le registre des routes', () {
    test('chaque onglet pointe vers une route existante', () {
      for (final tabs in NavigationLayouts.byRole.values) {
        for (final tab in tabs) {
          expect(
            routeForPath(tab.path),
            isNotNull,
            reason: 'l onglet ${tab.label} mene a ${tab.path}, route inconnue',
          );
        }
      }
    });

    test('un onglet exige la meme permission que sa route', () {
      // Sans cela, un onglet visible pourrait etre refuse par la
      // redirection du routeur : l'utilisateur cliquerait et reviendrait a
      // l accueil, sans explication.
      for (final tabs in NavigationLayouts.byRole.values) {
        for (final tab in tabs) {
          expect(
            routeForPath(tab.path)!.permission,
            tab.permission,
            reason: 'divergence sur ${tab.path}',
          );
        }
      }
    });

    test('aucune route ne reste injoignable', () {
      // Une route qui n'est ni un onglet, ni une fonctionnalite hors
      // onglets, ni une section commune du Compte est du code mort :
      // personne ne peut y arriver autrement qu'en tapant l'URL.
      final reachable = <String>{
        for (final tabs in NavigationLayouts.byRole.values)
          for (final tab in tabs) tab.path,
        for (final group in NavigationGroups.all)
          for (final entry in group.entries) entry.path,
        for (final entry in AccountSections.all) entry.path,
      };

      final orphans = shellRoutes
          .map((route) => route.path)
          .where((path) => !reachable.contains(path))
          .toList();

      expect(orphans, isEmpty, reason: 'routes injoignables : $orphans');
    });
  });

  group('Surface de navigation par role', () {
    // Liste explicite de tout ce qu'un role peut atteindre depuis
    // l'interface, quelle que soit la largeur d'ecran. C'est volontairement
    // du par coeur : un ecran qui disparait de la navigation disparait
    // aussi d'ici, donc du diff.
    //
    // C'est la contrepartie de l'ADR-005. Un onglet en trop se voit tout
    // de suite a l'ecran ; un chemin PERDU ne se voit jamais — la
    // permission reste accordee, PostgreSQL continue d'autoriser, et
    // l'interface ne le propose plus nulle part. C'est ce qui est arrive a
    // l'ecran Utilisateurs quand son onglet a quitte la barre de l'admin.
    //
    // Ne pas confondre avec « toute route permise a une entree », qui est
    // faux : `/collection` et `/production` lisent la meme donnee,
    // presentee pour deux metiers. Un responsable n'a pas besoin des deux.

    /// Present dans l'ecran Compte de tous les profils, sans exception.
    const common = <String>[
      '/guide',
      '/help',
      '/account/settings',
      '/about',
      '/legal',
      '/release-notes',
    ];

    final surfaces = <String, (AccessControl, List<String>)>{
      // UN GESTE, UN ROLE. Ces trois listes ne doivent presque pas se
      // recouper : ce qui s'y repete est de la consultation, jamais une
      // action. Voir la matrice de `permissions.dart`.
      'field_agent': (
        accessFor(OrgRole.fieldAgent),
        <String>[
          // Onglets : ses gestes quotidiens.
          '/collection', '/feed', '/history', '/account',
          // Hors onglets : declarer une mortalite, et consulter le cheptel
          // sur lequel il saisit.
          '/mortality', '/livestock',
        ],
      ),
      'farm_operator': (
        accessFor(OrgRole.farmOperator),
        <String>[
          // Onglets : le suivi du jour, les stocks, les deux ecritures.
          '/activity', '/inventory', '/sales', '/expenses', '/account',
          // Hors onglets : les creances qu'il relance, et le cheptel qu'il
          // consulte pour vendre des poules.
          '/receivables', '/livestock',
        ],
      ),
      'farm_manager': (
        accessFor(OrgRole.farmManager),
        <String>[
          // Onglets : il lit des resultats.
          '/dashboard', '/production', '/finance', '/account',
          // Hors onglets : le cheptel qu'il pilote, la structure qu'il
          // ouvre, les syntheses qu'il consulte.
          '/livestock', '/arrivals', '/movements', '/culling',
          '/receivables', '/margins', '/farms', '/users', '/reports',
        ],
      ),
      'platform_admin': (
        platformAccess,
        <String>[
          '/organizations', '/subscriptions', '/support', '/account',
          // Actes de structure, rares par nature.
          '/farms', '/users',
        ],
      ),
    };

    for (final entry in surfaces.entries) {
      test(entry.key, () {
        final (access, expected) = entry.value;

        final reachable = <String>{
          for (final tab in tabsFor(access)) tab.path,
          for (final extra in extrasFor(access)) extra.path,
          for (final section in AccountSections.all) section.path,
        };

        expect(reachable, {...expected, ...common});
      });
    }

    test('tout chemin atteignable est une route declaree', () {
      // Un lien vers une route inexistante mene a l'accueil sans un mot.
      for (final entry in surfaces.values) {
        for (final tab in <AppTab>[
          ...tabsFor(entry.$1),
          ...extrasFor(entry.$1),
          ...AccountSections.all,
        ]) {
          expect(
            routeForPath(tab.path),
            isNotNull,
            reason: '${tab.label} mene a ${tab.path}, route inconnue',
          );
        }
      }
    });

    test('tout chemin atteignable est autorise par la matrice', () {
      // La reciproque du filtrage : rien ne doit apparaitre que
      // PostgreSQL refuserait ensuite.
      for (final entry in surfaces.values) {
        final access = entry.$1;
        for (final tab in <AppTab>[
          ...tabsFor(access),
          ...extrasFor(access),
          ...AccountSections.all,
        ]) {
          expect(
            access.can(tab.permission),
            isTrue,
            reason: '${tab.label} exige ${tab.permission}, non accorde',
          );
        }
      }
    });
  });

  group('Aucun acces, aucun onglet', () {
    test('utilisateur non connecte', () {
      expect(tabsFor(const AccessControl.signedOut()), isEmpty);
      expect(homePathFor(const AccessControl.signedOut()), isNull);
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

      expect(tabsFor(suspended), isEmpty);
      expect(homePathFor(suspended), isNull);
    });
  });
}
