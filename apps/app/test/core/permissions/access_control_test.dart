import 'package:flutter_test/flutter_test.dart';
import 'package:wousson/core/permissions/access_control.dart';
import 'package:wousson/core/permissions/access_scope.dart';
import 'package:wousson/core/permissions/permissions.dart';
import 'package:wousson/core/permissions/roles.dart';

const _farmA = 'farm-a';
const _farmB = 'farm-b';
const _orgA = 'org-a';
const _orgB = 'org-b';

AccessControl _member(
  OrgRole role, {
  MemberStatus status = MemberStatus.active,
  Set<String> farms = const <String>{_farmA},
}) {
  return AccessControl(
    AccessScope(
      userId: 'user-1',
      organizationId: _orgA,
      role: role,
      status: status,
      farmIds: farms,
    ),
  );
}

void main() {
  group('Utilisateur non connecte', () {
    test('ne dispose d aucune permission', () {
      const access = AccessControl.signedOut();
      for (final permission in Permissions.all) {
        expect(
          access.can(permission),
          isFalse,
          reason: '$permission ne devrait pas etre accordee hors session',
        );
      }
    });
  });

  group('Statuts de compte', () {
    for (final status in <MemberStatus>[
      MemberStatus.invited,
      MemberStatus.suspended,
      MemberStatus.disabled,
    ]) {
      test('un responsable ${status.wireName} perd toutes ses permissions', () {
        final access = _member(OrgRole.farmManager, status: status);
        expect(access.grantedPermissions, isEmpty);
        expect(access.can(Permissions.financeRead), isFalse);
        expect(access.can(Permissions.productionCreate), isFalse);
      });
    }

    test('seul le statut actif ouvre des droits', () {
      final access = _member(OrgRole.farmManager);
      expect(access.can(Permissions.financeRead), isTrue);
    });
  });

  group('Agent terrain', () {
    late AccessControl access;
    setUp(() => access = _member(OrgRole.fieldAgent));

    test('saisit la production et les mortalites', () {
      expect(access.can(Permissions.productionCreate), isTrue);
      expect(access.can(Permissions.livestockMortalityCreate), isTrue);
      expect(access.can(Permissions.inventoryConsume), isTrue);
    });

    test('n accede pas aux finances, meme en lecture', () {
      expect(access.can(Permissions.financeRead), isFalse);
      expect(access.can(Permissions.financeCreate), isFalse);
      expect(access.can(Permissions.financeApprove), isFalse);
    });

    test(
      'ne gere ni les fermes, ni les entrees de stock, ni les utilisateurs',
      () {
        expect(access.can(Permissions.farmsCreate), isFalse);
        expect(access.can(Permissions.inventoryCreate), isFalse);
        expect(access.can(Permissions.usersManage), isFalse);
        expect(access.can(Permissions.livestockMovementCreate), isFalse);
      },
    );

    test('ne voit ni le tableau de bord ni les rapports', () {
      expect(access.can(Permissions.dashboardRead), isFalse);
      expect(access.can(Permissions.reportsRead), isFalse);
    });
  });

  group('Gestionnaire ferme', () {
    late AccessControl access;
    setUp(() => access = _member(OrgRole.farmOperator));

    test('tient les stocks et les finances', () {
      expect(access.can(Permissions.financeRead), isTrue);
      expect(access.can(Permissions.financeCreate), isTrue);
      expect(access.can(Permissions.inventoryCreate), isTrue);
    });

    test('ne cree pas de ferme et ne gere pas les utilisateurs', () {
      expect(access.can(Permissions.farmsCreate), isFalse);
      expect(access.can(Permissions.usersManage), isFalse);
      expect(access.can(Permissions.invitationsRead), isFalse);
    });

    test('ne lit pas le journal d audit', () {
      expect(access.can(Permissions.auditRead), isFalse);
    });
  });

  group('Responsable ferme', () {
    late AccessControl access;
    setUp(() => access = _member(OrgRole.farmManager));

    test('gere ses fermes, ses utilisateurs, et lit l audit', () {
      expect(access.can(Permissions.farmsUpdate), isTrue);
      expect(access.can(Permissions.usersManage), isTrue);
      expect(access.can(Permissions.auditRead), isTrue);
    });

    // IL NE CREE PAS DE FERME. Une ferme neuve doit etre mise en service
    // -- effectif de depart, perimetre, membres -- sans quoi elle entre
    // dans les moyennes de l'organisation avec un effectif nul. C'est
    // Wousson qui s'en charge, et la policy le refuse aussi.
    test('il n ouvre pas de ferme', () {
      expect(access.can(Permissions.farmsCreate), isFalse);
    });

    test('ne touche ni aux parametres globaux ni a la facturation', () {
      expect(access.can(Permissions.organizationsManage), isFalse);
      expect(access.can(Permissions.billingManage), isFalse);
    });

    test('consulte l abonnement sans le gerer', () {
      expect(access.can(Permissions.billingRead), isTrue);
      expect(access.can(Permissions.billingManage), isFalse);
    });
  });

  group('Equipe plateforme', () {
    const access = AccessControl(AccessScope.platform(userId: 'staff-1'));

    test('administre les organisations et la facturation', () {
      expect(access.can(Permissions.organizationsManage), isTrue);
      expect(access.can(Permissions.billingManage), isTrue);
      expect(access.can(Permissions.usersManage), isTrue);
    });

    test('n accede a aucune donnee metier', () {
      for (final permission in <String>[
        Permissions.productionRead,
        Permissions.productionCreate,
        Permissions.financeRead,
        Permissions.inventoryRead,
        Permissions.livestockRead,
      ]) {
        expect(
          access.can(permission),
          isFalse,
          reason:
              '$permission : ADR-004 reserve les donnees metier a un acces '
              'audite, jamais a une lecture directe',
        );
      }
    });
  });

  group('Perimetre ferme', () {
    test('une permission ne s applique qu aux fermes du perimetre', () {
      final access = _member(OrgRole.farmOperator, farms: <String>{_farmA});
      expect(access.can(Permissions.financeCreate), isTrue);
      expect(access.canInFarm(Permissions.financeCreate, _farmA), isTrue);
      expect(access.canInFarm(Permissions.financeCreate, _farmB), isFalse);
    });

    test('un perimetre large ne cree pas de permission absente', () {
      final access = _member(
        OrgRole.fieldAgent,
        farms: <String>{_farmA, _farmB},
      );
      expect(access.canInFarm(Permissions.financeRead, _farmA), isFalse);
      expect(access.canInFarm(Permissions.financeRead, _farmB), isFalse);
    });

    test('l organisation d un tiers reste hors de portee', () {
      final access = _member(OrgRole.farmManager);
      expect(access.canInOrganization(Permissions.usersManage, _orgA), isTrue);
      expect(access.canInOrganization(Permissions.usersManage, _orgB), isFalse);
    });
  });

  group('Robustesse', () {
    test('une permission inconnue declenche une assertion', () {
      final access = _member(OrgRole.farmManager);
      expect(
        () => access.can('finance.destroy-everything'),
        throwsA(isA<AssertionError>()),
      );
    });

    test('canAll et canAny', () {
      final access = _member(OrgRole.fieldAgent);
      expect(
        access.canAll(<String>[
          Permissions.productionCreate,
          Permissions.productionRead,
        ]),
        isTrue,
      );
      expect(
        access.canAll(<String>[
          Permissions.productionCreate,
          Permissions.financeRead,
        ]),
        isFalse,
      );
      expect(
        access.canAny(<String>[
          Permissions.financeRead,
          Permissions.productionCreate,
        ]),
        isTrue,
      );
    });

    test('un role inconnu venu de l API ne devient jamais un acces', () {
      expect(OrgRole.tryParse('platform_admin'), isNull);
      expect(OrgRole.tryParse('super_admin'), isNull);
      expect(OrgRole.tryParse(null), isNull);
      expect(MemberStatus.tryParse('actif'), isNull);
    });

    test('les noms transmis correspondent aux types PostgreSQL', () {
      expect(
        OrgRole.values.map((r) => r.wireName),
        containsAll(<String>['farm_manager', 'farm_operator', 'field_agent']),
      );
      expect(OrgRole.values, hasLength(3));
      expect(
        MemberStatus.values.map((s) => s.wireName),
        containsAll(<String>['invited', 'active', 'suspended', 'disabled']),
      );
    });
  });

  group('Coherence du catalogue', () {
    test('toute permission accordee existe au catalogue', () {
      for (final entry in PermissionMatrix.asMap.entries) {
        for (final permission in entry.value) {
          expect(
            Permissions.all,
            contains(permission),
            reason: '${entry.key} recoit "$permission", absente du catalogue',
          );
        }
      }
    });

    test('aucune permission n est orpheline', () {
      final granted = <String>{
        for (final set in PermissionMatrix.asMap.values) ...set,
      };
      final orphans = Permissions.all.difference(granted);
      expect(
        orphans,
        isEmpty,
        reason: 'permissions accordees a personne : $orphans',
      );
    });

    // LES ROLES NE SONT PAS EMBOITES.
    //
    // Deux tests affirmaient ici l'inverse : agent ⊂ gestionnaire ⊂
    // responsable. Ce modele hierarchique donnait au responsable tous les
    // droits de ses equipes, et produisait trois profils aux perimetres
    // presque identiques -- 21 entrees de navigation contre 18 contre 9,
    // avec un recouvrement quasi total.
    //
    // Le modele retenu repartit par GESTE : qui fait quoi, et non qui est
    // le plus haut place. Ces tests fixent la separation dans les deux
    // sens, pour qu'un elargissement « pratique » ne la defasse pas en
    // silence.

    test('la donnee de base appartient a l agent terrain', () {
      final agentOnly = <String>{
        // `production.create` a quitte cette liste un temps, puis y est
        // revenu : la saisie de la collecte avait ete ouverte au
        // responsable, et cette ouverture a ete reprise. Voir l'ADR-011,
        // abandonnee.
        Permissions.productionCreate,
        Permissions.productionUpdate,
        Permissions.livestockMortalityCreate,
        Permissions.inventoryConsume,
      };

      expect(
        PermissionMatrix.forOrgRole(OrgRole.fieldAgent),
        containsAll(agentOnly),
      );

      for (final role in <OrgRole>[OrgRole.farmManager, OrgRole.farmOperator]) {
        final granted = PermissionMatrix.forOrgRole(role);
        expect(
          granted.intersection(agentOnly),
          isEmpty,
          reason:
              '${role.wireName} ne doit pas pouvoir produire la donnee de '
              'base : c est le geste de l agent, et lui seul',
        );
      }
    });

    test('le responsable ne produit aucune donnee de terrain', () {
      // CE QU'IL LIT N'EST PAS CE QU'IL ECRIT. Compter les oeufs, declarer
      // une mortalite, sortir de l'aliment : trois gestes de l'agent. Les
      // partager rendrait indiscernable qui a reellement fait quoi, et
      // « qui a compte ces oeufs » cesserait d'avoir une reponse.
      //
      // `production.create` lui a ete accorde un temps (ADR-011) puis
      // repris. Ce test existe pour que la reprise tienne.
      final manager = PermissionMatrix.forOrgRole(OrgRole.farmManager);

      expect(manager, contains(Permissions.productionRead));
      expect(manager, isNot(contains(Permissions.productionCreate)));
      expect(manager, isNot(contains(Permissions.productionUpdate)));

      // Le gestionnaire non plus : il tient les comptes, pas le poulailler.
      final operator = PermissionMatrix.forOrgRole(OrgRole.farmOperator);
      expect(operator, isNot(contains(Permissions.productionCreate)));
      expect(operator, isNot(contains(Permissions.productionUpdate)));
    });

    test('la structure et le pilotage restent au seul responsable', () {
      // OUVRIR UNE FERME, NOMMER QUELQU'UN, LIRE LES INDICATEURS. Trois
      // actes de decision, pas d'execution. Ils n'appartiennent qu'a lui.
      //
      // `livestock.movement.create` a quitte cette liste : le gestionnaire
      // enregistre les arrivages, reformes et transferts, comme
      // `docs/roles-access.md` le prevoyait depuis le debut. La policy ne
      // suivait pas, et l'ecart ne se voyait pas a la lecture.
      final managerOnly = <String>{
        Permissions.farmsUpdate,
        Permissions.usersManage,
        Permissions.reportsRead,
      };

      expect(
        PermissionMatrix.forOrgRole(OrgRole.farmManager),
        containsAll(managerOnly),
      );

      for (final role in <OrgRole>[OrgRole.farmOperator, OrgRole.fieldAgent]) {
        expect(
          PermissionMatrix.forOrgRole(role).intersection(managerOnly),
          isEmpty,
          reason: 'ouvrir une ferme ou nommer quelqu un est une decision',
        );
      }
    });

    test('le mouvement de cheptel se partage, la mortalite jamais', () {
      // LA MORTALITE RESTE A L'AGENT, SEUL, et c'est ce qui rend l'origine
      // d'une saisie certaine. Le mouvement, lui, est une ecriture
      // administrative : elle accompagne une facture ou une vente.
      for (final role in <OrgRole>[OrgRole.farmManager, OrgRole.farmOperator]) {
        final matrix = PermissionMatrix.forOrgRole(role);
        expect(matrix, contains(Permissions.livestockMovementCreate));
        expect(matrix, isNot(contains(Permissions.livestockMortalityCreate)));
      }

      final agent = PermissionMatrix.forOrgRole(OrgRole.fieldAgent);
      expect(agent, contains(Permissions.livestockMortalityCreate));
      expect(agent, isNot(contains(Permissions.livestockMovementCreate)));
    });

    test('les stocks et les ecritures appartiennent au seul gestionnaire', () {
      final operatorOnly = <String>{
        Permissions.inventoryCreate,
        Permissions.inventoryUpdate,
        Permissions.financeCreate,
        Permissions.financeApprove,
      };

      expect(
        PermissionMatrix.forOrgRole(OrgRole.farmOperator),
        containsAll(operatorOnly),
      );

      for (final role in <OrgRole>[OrgRole.farmManager, OrgRole.fieldAgent]) {
        expect(
          PermissionMatrix.forOrgRole(role).intersection(operatorOnly),
          isEmpty,
          reason: 'le responsable lit les comptes, il ne les tient pas',
        );
      }
    });

    test('aucun role client ne contient un autre', () {
      // La propriete generale, qui rattraperait un elargissement qu'aucun
      // des trois tests ci-dessus ne vise nommement.
      for (final a in OrgRole.values) {
        for (final b in OrgRole.values) {
          if (a == b) continue;
          expect(
            PermissionMatrix.forOrgRole(
              b,
            ).difference(PermissionMatrix.forOrgRole(a)),
            isNotEmpty,
            reason:
                '${b.wireName} serait entierement contenu dans '
                '${a.wireName} : les deux roles feraient double emploi',
          );
        }
      }
    });

    test('la lecture, elle, se partage', () {
      // La separation porte sur les GESTES, pas sur la consultation. Un
      // responsable qui ne verrait pas la production de sa ferme ne
      // pourrait pas la piloter.
      const shared = <String>{
        Permissions.productionRead,
        Permissions.inventoryRead,
        Permissions.livestockRead,
        Permissions.profileRead,
      };

      for (final role in OrgRole.values) {
        expect(PermissionMatrix.forOrgRole(role), containsAll(shared));
      }
    });
  });
}
