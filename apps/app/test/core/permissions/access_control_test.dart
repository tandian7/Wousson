import 'package:flutter_test/flutter_test.dart';
import 'package:wousson/core/permissions/access_control.dart';
import 'package:wousson/core/permissions/access_scope.dart';
import 'package:wousson/core/permissions/permissions.dart';
import 'package:wousson/core/permissions/roles.dart';

const _farmA = 'farm-a';
const _farmB = 'farm-b';
const _orgA = 'org-a';
const _orgB = 'org-b';

/// Un gestionnaire porte les quatre blocs sauf precision, comme apres la
/// migration de l'ADR-027 ; un responsable aucun.
AccessControl _member(
  OrgRole role, {
  MemberStatus status = MemberStatus.active,
  Set<String> farms = const <String>{_farmA},
  Set<MemberDuty>? duties,
}) {
  return AccessControl(
    AccessScope(
      userId: 'user-1',
      organizationId: _orgA,
      role: role,
      duties:
          duties ??
          (role == OrgRole.farmOperator
              ? MemberDuty.values.toSet()
              : const <MemberDuty>{}),
      status: status,
      farmIds: farms,
    ),
  );
}

/// Gestionnaire avec ses quatre blocs.
final Set<String> _fullOperator = PermissionMatrix.forMember(
  OrgRole.farmOperator,
  MemberDuty.values.toSet(),
);

void main() {
  group('Utilisateur non connecte', () {
    test('ne dispose d’aucune permission', () {
      const access = AccessControl.signedOut();
      for (final permission in Permissions.all) {
        expect(
          access.can(permission),
          isFalse,
          reason: '$permission ne devrait pas être accordée hors session',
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

  group('Gestionnaire ferme', () {
    late AccessControl access;
    setUp(() => access = _member(OrgRole.farmOperator));

    test('tient les stocks et les finances', () {
      expect(access.can(Permissions.financeRead), isTrue);
      expect(access.can(Permissions.salesCreate), isTrue);
      expect(access.can(Permissions.expensesCreate), isTrue);
      expect(access.can(Permissions.inventoryCreate), isTrue);
    });

    // LES QUATRE DROITS REPRIS A L'AGENT TERRAIN (ADR-020). Ils ne sont
    // pas un supplement de confort : sans eux, une ferme sans agent ne
    // pouvait enregistrer ni sa collecte du soir ni ses mortalites.
    test('produit la donnée de base : collecte, mortalité, aliment', () {
      expect(access.can(Permissions.productionCreate), isTrue);
      expect(access.can(Permissions.productionUpdate), isTrue);
      expect(access.can(Permissions.livestockMortalityCreate), isTrue);
      expect(access.can(Permissions.inventoryConsume), isTrue);
    });

    test('ne créé pas de ferme et ne gère pas les utilisateurs', () {
      expect(access.can(Permissions.farmsCreate), isFalse);
      expect(access.can(Permissions.usersManage), isFalse);
      expect(access.can(Permissions.invitationsRead), isFalse);
    });

    test('ne lit pas le journal d’audit', () {
      expect(access.can(Permissions.auditRead), isFalse);
    });
  });

  group('Responsable ferme', () {
    late AccessControl access;
    setUp(() => access = _member(OrgRole.farmManager));

    test('gère ses fermes, ses utilisateurs, et lit l’audit', () {
      expect(access.can(Permissions.farmsUpdate), isTrue);
      expect(access.can(Permissions.usersManage), isTrue);
      expect(access.can(Permissions.auditRead), isTrue);
    });

    // IL NE CREE PAS DE FERME. Une ferme neuve doit etre mise en service
    // effectif de depart, perimetre, membres, sans quoi elle entre
    // dans les moyennes de l'organisation avec un effectif nul. C'est
    // Wousson qui s'en charge, et la policy le refuse aussi.
    test('il n’ouvre pas de ferme', () {
      expect(access.can(Permissions.farmsCreate), isFalse);
    });

    test('ne touche ni aux paramètres globaux ni à la facturation', () {
      expect(access.can(Permissions.organizationsManage), isFalse);
      expect(access.can(Permissions.billingManage), isFalse);
    });

    test('consulte l’abonnement sans le gérer', () {
      expect(access.can(Permissions.billingRead), isTrue);
      expect(access.can(Permissions.billingManage), isFalse);
    });
  });

  group('Blocs de gestes (ADR-027)', () {
    test('chaque bloc ouvre ses gestes, et ceux-là seulement', () {
      for (final duty in MemberDuty.values) {
        final access = _member(
          OrgRole.farmOperator,
          duties: <MemberDuty>{duty},
        );
        for (final other in MemberDuty.values) {
          for (final permission in PermissionMatrix.forDuty(other)) {
            expect(
              access.can(permission),
              other == duty ||
                  PermissionMatrix.forDuty(duty).contains(permission),
              reason: '${duty.wireName} / $permission',
            );
          }
        }
      }
    });

    test('sans bloc, un gestionnaire lit et ne saisit rien', () {
      final access = _member(
        OrgRole.farmOperator,
        duties: const <MemberDuty>{},
      );
      expect(access.can(Permissions.productionRead), isTrue);
      expect(access.can(Permissions.financeRead), isTrue);
      for (final duty in MemberDuty.values) {
        for (final permission in PermissionMatrix.forDuty(duty)) {
          expect(access.can(permission), isFalse, reason: permission);
        }
      }
    });

    test('le responsable qui prend la collecte garde ses décisions', () {
      final access = _member(
        OrgRole.farmManager,
        duties: <MemberDuty>{MemberDuty.collection},
      );
      expect(access.can(Permissions.productionCreate), isTrue);
      expect(access.can(Permissions.livestockLayingStartCreate), isTrue);
      expect(access.can(Permissions.financeClose), isTrue);
      expect(access.can(Permissions.usersManage), isTrue);
      expect(access.can(Permissions.salesCreate), isFalse);
    });

    test('sans bloc, le responsable ne saisit rien', () {
      expect(
        _member(OrgRole.farmManager).can(Permissions.productionCreate),
        isFalse,
      );
    });

    test('un bloc ne donne jamais un geste de décision', () {
      const decisions = <String>{
        Permissions.usersManage,
        Permissions.invitationsManage,
        Permissions.financeClose,
        Permissions.organizationsSettings,
        Permissions.organizationsDelete,
        Permissions.billingPay,
      };
      for (final duty in MemberDuty.values) {
        expect(
          PermissionMatrix.forDuty(duty).intersection(decisions),
          isEmpty,
          reason: duty.wireName,
        );
      }
    });
  });

  group('Équipe plateforme', () {
    const access = AccessControl(AccessScope.platform(userId: 'staff-1'));

    test('administre les organisations et la facturation', () {
      expect(access.can(Permissions.organizationsManage), isTrue);
      expect(access.can(Permissions.billingManage), isTrue);
      expect(access.can(Permissions.usersManage), isTrue);
    });

    test('n’accede à aucune donnée métier', () {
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
              '$permission : ADR-004 réserve les données métier à un accès '
              'audité, jamais à une lecture directe',
        );
      }
    });
  });

  group('Périmètre ferme', () {
    test('une permission ne s’applique qu’aux fermes du périmètre', () {
      final access = _member(OrgRole.farmOperator, farms: <String>{_farmA});
      expect(access.can(Permissions.salesCreate), isTrue);
      expect(access.canInFarm(Permissions.salesCreate, _farmA), isTrue);
      expect(access.canInFarm(Permissions.salesCreate, _farmB), isFalse);
    });

    test('un périmètre large ne créé pas de permission absente', () {
      final access = _member(
        OrgRole.farmOperator,
        farms: <String>{_farmA, _farmB},
      );
      expect(access.canInFarm(Permissions.reportsRead, _farmA), isFalse);
      expect(access.canInFarm(Permissions.reportsRead, _farmB), isFalse);
    });

    test('l’organisation d’un tiers reste hors de portée', () {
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
      final access = _member(OrgRole.farmOperator);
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
          Permissions.reportsRead,
        ]),
        isFalse,
      );
      expect(
        access.canAny(<String>[
          Permissions.reportsRead,
          Permissions.productionCreate,
        ]),
        isTrue,
      );
    });

    test('un rôle inconnu venu de l’API ne devient jamais un accès', () {
      expect(OrgRole.tryParse('platform_admin'), isNull);
      expect(OrgRole.tryParse('super_admin'), isNull);
      // Le role retire par l'ADR-020. La valeur survit dans le type
      // PostgreSQL pour le journal d'audit ; ici elle ne vaut aucun droit.
      expect(OrgRole.tryParse('field_agent'), isNull);
      expect(OrgRole.tryParse(null), isNull);
      expect(MemberStatus.tryParse('actif'), isNull);
    });

    test('les noms transmis correspondent aux types PostgreSQL', () {
      expect(
        OrgRole.values.map((r) => r.wireName),
        containsAll(<String>['farm_manager', 'farm_operator']),
      );
      expect(OrgRole.values, hasLength(2));
      expect(
        MemberStatus.values.map((s) => s.wireName),
        containsAll(<String>['invited', 'active', 'suspended', 'disabled']),
      );
    });
  });

  group('Coherence du catalogue', () {
    test('toute permission accordée existe au catalogue', () {
      for (final entry in PermissionMatrix.asMap.entries) {
        for (final permission in entry.value) {
          expect(
            Permissions.all,
            contains(permission),
            reason: '${entry.key} reçoit "$permission", absente du catalogue',
          );
        }
      }
    });

    test('aucune permission n’est orpheline', () {
      final granted = <String>{
        for (final set in PermissionMatrix.asMap.values) ...set,
      };
      final orphans = Permissions.all.difference(granted);
      expect(
        orphans,
        isEmpty,
        reason: 'permissions accordées à personne : $orphans',
      );
    });

    // LES ROLES NE SONT PAS EMBOITES.
    //
    // Deux tests affirmaient ici l'inverse : agent ⊂ gestionnaire ⊂
    // responsable. Ce modele hierarchique donnait au responsable tous les
    // droits de ses equipes, et produisait trois profils aux perimetres
    // presque identiques, 21 entrees de navigation contre 18 contre 9,
    // avec un recouvrement quasi total.
    //
    // Le modele retenu repartit par GESTE : qui fait quoi, et non qui est
    // le plus haut place. Ces tests fixent la separation dans les deux
    // sens, pour qu'un elargissement « pratique » ne la defasse pas en
    // silence.

    test('la donnée de base appartient au bloc Collecte, jamais au rôle', () {
      final operatorOnly = <String>{
        // `production.create` a quitte cette liste un temps, puis y est
        // revenu : la saisie de la collecte avait ete ouverte au
        // responsable, et cette ouverture a ete reprise. Voir l'ADR-011,
        // abandonnee. L'ADR-020 la lui a rendue une seconde fois, en
        // faisant disparaitre celui qui la detenait.
        Permissions.productionCreate,
        Permissions.productionUpdate,
        Permissions.livestockMortalityCreate,
        Permissions.inventoryConsume,
      };

      // Depuis l'ADR-027, c'est le bloc qui l'ouvre, pas le role : ni le
      // gestionnaire ni le responsable ne l'ont sans lui.
      expect(_fullOperator, containsAll(operatorOnly));
      expect(
        PermissionMatrix.forOrgRole(
          OrgRole.farmOperator,
        ).intersection(operatorOnly),
        isEmpty,
      );

      expect(
        PermissionMatrix.forOrgRole(
          OrgRole.farmManager,
        ).intersection(operatorOnly),
        isEmpty,
        reason:
            'le responsable ne doit pas pouvoir produire la donnée de base : '
            'c’est le geste du gestionnaire, et lui seul',
      );
    });

    test('le responsable ne produit aucune donnée de terrain', () {
      // CE QU'IL LIT N'EST PAS CE QU'IL ECRIT. Compter les oeufs, declarer
      // une mortalite, sortir de l'aliment : trois gestes de l'agent. Les
      // partager rendrait indiscernable qui a reellement fait quoi, et
      // « qui a compte ces oeufs » cesserait d'avoir une reponse.
      //
      // `production.create` lui a ete accorde un temps (ADR-011) puis
      // repris. Ce test existe pour que la reprise tienne, y compris apres
      // l'ADR-020 : le geste a change de main, il n'a pas ete partage.
      final manager = PermissionMatrix.forOrgRole(OrgRole.farmManager);

      expect(manager, contains(Permissions.productionRead));
      expect(manager, isNot(contains(Permissions.productionCreate)));
      expect(manager, isNot(contains(Permissions.productionUpdate)));
      expect(manager, isNot(contains(Permissions.livestockMortalityCreate)));
      expect(manager, isNot(contains(Permissions.inventoryConsume)));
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

      expect(
        PermissionMatrix.forOrgRole(
          OrgRole.farmOperator,
        ).intersection(managerOnly),
        isEmpty,
        reason: 'ouvrir une ferme ou nommer quelqu’un est une décision',
      );
    });

    test('le mouvement de cheptel se partage, la mortalité jamais', () {
      // LA MORTALITE RESTE HORS DE PORTEE DU RESPONSABLE : constater une
      // mort est un geste de terrain, et c'est le gestionnaire qui est sur
      // le terrain. Le mouvement, lui, est une ecriture administrative,
      // elle accompagne une facture ou une vente, et les deux l'ont.
      expect(
        PermissionMatrix.forOrgRole(OrgRole.farmManager),
        contains(Permissions.livestockMovementCreate),
      );
      expect(_fullOperator, contains(Permissions.livestockMovementCreate));

      expect(_fullOperator, contains(Permissions.livestockMortalityCreate));
      expect(
        PermissionMatrix.forOrgRole(OrgRole.farmManager),
        isNot(contains(Permissions.livestockMortalityCreate)),
      );
    });

    test('les stocks et les écritures appartiennent au seul gestionnaire', () {
      final operatorOnly = <String>{
        Permissions.inventoryCreate,
        Permissions.inventoryUpdate,
        Permissions.salesCreate,
        Permissions.salesApprove,
        Permissions.expensesCreate,
        Permissions.expensesApprove,
      };

      expect(_fullOperator, containsAll(operatorOnly));

      expect(
        PermissionMatrix.forOrgRole(
          OrgRole.farmManager,
        ).intersection(operatorOnly),
        isEmpty,
        reason: 'le responsable lit les comptes, il ne les tient pas',
      );
    });

    test('aucun rôle client ne contient un autre', () {
      // La propriete generale, qui rattraperait un elargissement qu'aucun
      // des tests ci-dessus ne vise nommement. Elle vaut surtout depuis
      // qu'ils ne sont que deux : un role entierement contenu dans l'autre
      // ne serait plus un role, seulement une version diminuee.
      for (final a in OrgRole.values) {
        for (final b in OrgRole.values) {
          if (a == b) continue;
          expect(
            PermissionMatrix.forOrgRole(
              b,
            ).difference(PermissionMatrix.forOrgRole(a)),
            isNotEmpty,
            reason:
                '${b.wireName} serait entièrement contenu dans '
                '${a.wireName} : les deux rôles feraient double emploi',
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
