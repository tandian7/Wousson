import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wousson/app/shell/navigation_groups.dart';
import 'package:wousson/app/shell/navigation_layout.dart';
import 'package:wousson/app/shell/shell_routes.dart';
import 'package:wousson/core/i18n/l10n.dart';
import 'package:wousson/core/permissions/access_control.dart';
import 'package:wousson/core/permissions/access_scope.dart';
import 'package:wousson/core/permissions/permissions.dart';
import 'package:wousson/core/permissions/roles.dart';
import 'package:wousson/l10n/generated/app_localizations.dart';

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
      // Un gestionnaire porte ses quatre blocs, comme apres la migration
      // de l'ADR-027.
      duties: role == OrgRole.farmOperator
          ? MemberDuty.values.toSet()
          : const <MemberDuty>{},
      status: MemberStatus.active,
      farmIds: const <String>{'farm'},
    ),
  );

  const platformAccess = AccessControl(AccessScope.platform(userId: 'staff'));

  group('Nombre d’onglets par rôle', () {
    // Quatre ou cinq, selon ce que le travail quotidien du role exige. Ce
    // qu'il fait rarement descend dans « Autres fonctionnalites ».
    const expected = <String, int>{
      'farm_operator': 5,
      'farm_manager': 5,
      'platform_admin': 5,
    };

    for (final role in OrgRole.values) {
      test('${role.wireName} : ${expected[role.wireName]} onglets', () {
        expect(tabsFor(accessFor(role)), hasLength(expected[role.wireName]));
      });
    }

    test('responsable qui porte la collecte : pas d’onglet Collecte', () {
      // ADR-032 : la barre ne change pas ; la collecte vit dans « Autres
      // fonctionnalites », et ses droits restent ceux du bloc.
      final access = AccessControl(
        accessFor(
          OrgRole.farmManager,
        ).scope.copyWith(duties: <MemberDuty>{MemberDuty.collection}),
      );
      final tabs = tabsFor(access);
      expect(tabs, hasLength(5));
      expect(tabs.map((t) => t.path), isNot(contains('/collection')));
      expect(homePathFor(access), '/home');
      expect(extrasFor(access).map((t) => t.path), contains('/collection'));
    });

    test('platform_admin : 5 onglets', () {
      // Pilotage, Clients, Fermes, Paiement, Compte. Le Support a quitte
      // la barre, pas la console (ADR-040).
      expect(tabsFor(platformAccess), hasLength(5));
      expect(homePathFor(platformAccess), '/platform/dashboard');
      expect(
        extrasFor(platformAccess).map((t) => t.path),
        contains('/support'),
      );
    });

    test('jamais plus de cinq, une barre de téléphone n’en tient pas plus', () {
      for (final tabs in NavigationLayouts.byRole.values) {
        expect(tabs.length, lessThanOrEqualTo(5));
      }
    });
  });

  group('Les libellés d’onglet tiennent dans une barre', () {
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
        // Dans CHAQUE langue : « Production » tient en dix lettres dans
        // les deux, « Receivables » n'en tiendrait pas.
        final tooLong = <String>[
          for (final locale in AppLocalizations.supportedLocales)
            for (final tab in entry.value)
              if (tab.label.of(lookupAppLocalizations(locale)).length >
                  maxTabLabel)
                '${tab.label.of(lookupAppLocalizations(locale))} '
                    '(${locale.languageCode})',
        ];

        expect(
          tooLong,
          isEmpty,
          reason:
              'un libellé d’onglet tient en un mot court. Au-delà de '
              '$maxTabLabel caractères, raccourcir le mot plutôt qu’élargir la '
              'barre : c’est le téléphone qui commande, pas l’inverse',
        );
      });
    }

    test('les entrées de la fiche Compte ne sont pas contraintes', () {
      // Verifie que la regle ci-dessus ne s'est pas etendue par accident au
      // reste : ces libelles ont le droit d etre explicites.
      final fr = lookupAppLocalizations(const Locale('fr'));
      final labels = <String>[
        for (final entry in AccountSections.all) entry.label.of(fr),
        for (final entry in SiteSections.all) entry.label.of(fr),
      ];

      expect(labels.any((l) => l.length > maxTabLabel), isTrue);
    });
  });

  group('Retire de la barre n’est pas retire des droits', () {
    // Le point le plus important de ce fichier. Chacun de ces ecrans a
    // quitte une barre de navigation. Aucun n'a quitte la matrice de
    // permissions, et PostgreSQL continue de les autoriser.
    //
    // Si un nettoyage futur « alignait » la matrice sur la barre, il
    // retirerait un droit reel sans que rien ne le signale. Ce test est la
    // pour que ce nettoyage echoue.
    //
    // LES DEUX CAS `platform_admin` ONT ETE RETIRES. `/users` et `/farms`
    // ne sont plus seulement hors de sa barre : ils sont hors de son
    // PERIMETRE. L'ADR-004 pose qu'il n'appartient a aucune organisation ;
    // l'equipe d'une ferme et la liste des fermes d'un client ne le
    // regardent pas.
    //
    // Ses permissions n'ont pas bouge pour autant, il garde
    // `users.manage` pour designer un responsable, et c'est le test
    // suivant qui le verifie.
    final cases = <(String, AccessControl, String, String)>[
      (
        'farm_manager',
        accessFor(OrgRole.farmManager),
        // `/livestock` occupait cette place : c'est devenu son onglet
        // « Effectif ». `/dashboard` a pris le relais, puis a ete supprime
        // avec son ecran.
        //
        // `/farms` illustre desormais la regle : consulter et renommer ses
        // fermes est rare, cela n'a jamais eu sa place dans une barre
        // parcourue chaque jour, et `farms.update` reste accorde,
        // PostgreSQL l'autorise.
        //
        // `farms.create`, LUI, A ETE RETIRE, matrice et policy ensemble :
        // ce n'est pas un ecran disparu de la barre, c'est un droit qui
        // n'existe plus pour ce role. Ouvrir une ferme demande de la mettre
        // en service, et c'est Wousson qui le fait.
        '/farms',
        Permissions.farmsUpdate,
      ),
      (
        'farm_operator',
        accessFor(OrgRole.farmOperator),
        '/livestock',
        Permissions.livestockRead,
      ),
      (
        'farm_operator',
        accessFor(OrgRole.farmOperator),
        // LE CAS LE PLUS COUTEUX DE CETTE LISTE. Declarer une mortalite est
        // un geste QUOTIDIEN, et sa barre est pleine a cinq. L'ADR-020 le
        // laisse hors barre en connaissance de cause ; la piste reste sa
        // fusion dans l'ecran Collecte, pas une sixieme entree.
        '/mortality',
        Permissions.livestockMortalityCreate,
      ),
    ];

    for (final (role, access, path, permission) in cases) {
      test('$role garde $permission pour $path', () {
        expect(
          tabsFor(access).map((t) => t.path),
          isNot(contains(path)),
          reason: 'cet écran ne doit pas être un onglet',
        );
        expect(access.can(permission), isTrue);
        expect(extrasFor(access).map((t) => t.path), contains(path));
        expect(routeForPath(path), isNotNull);
      });
    }
  });

  group('L’administrateur Wousson n’est pas un utilisateur de ferme', () {
    // ADR-004 : il n'appartient a aucune organisation. Ce qui l'en separe
    // n'est pas un droit, il possede `users.manage`, il lui faut
    // designer un responsable, mais un PERIMETRE, declare dans
    // `NavigationScope`.
    const interdits = <String>[
      '/users', // l equipe d une organisation
      '/farms', // les fermes d UN client
      '/livestock', '/production', '/finance', '/collection', '/inventory',
      '/sales', '/expenses', '/receivables', '/margins', '/bilan',
    ];

    test('aucun écran client ne lui est propose', () {
      final joignables = <String>{
        for (final tab in tabsFor(platformAccess)) tab.path,
        for (final extra in extrasFor(platformAccess)) extra.path,
      };

      for (final path in interdits) {
        expect(
          joignables,
          isNot(contains(path)),
          reason:
              '$path est un écran de ferme : l’administrateur Wousson ne '
              'doit pas se le voir proposer',
        );
      }
    });

    test('ses permissions ne sont pas retirées pour autant', () {
      // Retirer le droit au lieu de l'ecran casserait la designation d'un
      // responsable, qui passe par `users.manage`.
      expect(platformAccess.can(Permissions.usersManage), isTrue);
      expect(platformAccess.can(Permissions.farmsCreate), isTrue);
    });

    test('ses quatre responsabilités lui sont proposées', () {
      final joignables = <String>{
        for (final tab in tabsFor(platformAccess)) tab.path,
        for (final extra in extrasFor(platformAccess)) extra.path,
      };

      expect(
        joignables,
        containsAll(<String>[
          '/organizations',
          '/platform/farms',
          '/support',
          '/subscriptions',
        ]),
      );
    });
  });

  group('Aucune disposition ne promet ce que la matrice refusé', () {
    // Si un onglet exigeait une permission absente de la matrice du role,
    // il disparaitrait du filtrage : la disposition afficherait quatre
    // onglets au lieu de cinq, et le role perdrait silencieusement une
    // fonction. Ce test attrape l'ecart des deux cotes a la fois.
    for (final entry in NavigationLayouts.byRole.entries) {
      test('${entry.key} : chaque onglet est couvert par une permission', () {
        final granted = PermissionMatrix.asMap[entry.key]!;

        final orphans = entry.value
            .where((tab) => !granted.contains(tab.permission))
            .map((tab) => '${tab.label} (${tab.permission})')
            .toList();

        expect(
          orphans,
          isEmpty,
          reason:
              'ces onglets mèneraient à un écran refusé par PostgreSQL, ou '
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
        expect(tabs.last.label, NavLabel.account);
      });
    }

    test('l’équipe plateforme l’a aussi', () {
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
            reason: 'l’onglet ${tab.label} mène à ${tab.path}, route inconnue',
          );
        }
      }
    });

    test('un onglet visible mène toujours à une route autorisée', () {
      // LA PROPRIETE EST UNE IMPLICATION, PAS UNE EGALITE.
      //
      // Le danger est qu'un onglet s'affiche et que la redirection du
      // routeur le refuse juste apres : l'utilisateur clique et revient a
      // l'accueil, sans explication. Cela n'arrive que dans UN sens,
      // quand l'onglet est plus permissif que sa route.
      //
      // L'inverse est legitime et desormais employe. `/sales` exige
      // `finance.read`, parce que le responsable y lit l'historique
      // derriere son indicateur Ventes ; l'ONGLET « Ventes » du
      // gestionnaire, lui, exige `finance.create`, parce que dans une barre
      // ce mot designe le geste de vendre, pas la consultation. L'onglet
      // est plus strict que sa route, et personne ne rebondit.
      //
      // On verifie donc l'implication, role par role : si l'onglet est
      // visible, la route est autorisee.
      for (final role in OrgRole.values) {
        final access = accessFor(role);
        for (final tab in NavigationLayouts.byRole[role.wireName]!) {
          if (!access.can(tab.permission)) continue;
          expect(
            access.can(routeForPath(tab.path)!.permission),
            isTrue,
            reason:
                '${role.wireName} voit l’onglet ${tab.label} mais la route '
                '${tab.path} lui serait refusée',
          );
        }
      }

      for (final tab in NavigationLayouts.platformAdmin) {
        if (!platformAccess.can(tab.permission)) continue;
        expect(
          platformAccess.can(routeForPath(tab.path)!.permission),
          isTrue,
          reason:
              'platform_admin voit l’onglet ${tab.label} mais la route '
              '${tab.path} lui serait refusée',
        );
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

        // LA CLOCHE EST UNE QUATRIEME PORTE. Elle vit dans la barre haute,
        // donc sur chaque ecran et aux deux dispositions : les alertes ne
        // sont pas orphelines, elles sont atteignables de partout.
        '/notifications',

        // LE PANNEAU FACTURATION EN EST UNE CINQUIEME. Le bouton
        // « Regler l abonnement » y est gate sur `billing.pay`, donc
        // invisible a qui ne l'a pas, c'est ce que `AccountSections`,
        // qui ne filtre rien, ne saurait pas faire.
        '/subscription',
      };

      // UNE FICHE DE DETAIL N'EST PAS UN ORPHELIN. `/organizations/:id`
      // s'ouvre en touchant une ligne de la liste Clients, jamais depuis
      // un menu, on ne met pas dans une barre une entree par client.
      //
      // Le reste de la regle tient : la fiche porte une permission, la
      // redirection du routeur la verifie, et RLS refuserait les donnees.
      final orphans = shellRoutes
          .map((route) => route.path)
          .where((path) => !path.contains(':'))
          .where((path) => !reachable.contains(path))
          .toList();

      expect(orphans, isEmpty, reason: 'routes injoignables : $orphans');
    });
  });

  group('Surface de navigation par rôle', () {
    // Liste explicite de tout ce qu'un role peut atteindre depuis
    // l'interface, quelle que soit la largeur d'ecran. C'est volontairement
    // du par coeur : un ecran qui disparait de la navigation disparait
    // aussi d'ici, donc du diff.
    //
    // C'est la contrepartie de l'ADR-005. Un onglet en trop se voit tout
    // de suite a l'ecran ; un chemin PERDU ne se voit jamais, la
    // permission reste accordee, PostgreSQL continue d'autoriser, et
    // l'interface ne le propose plus nulle part. C'est ce qui est arrive a
    // l'ecran Utilisateurs quand son onglet a quitte la barre de l'admin.
    //
    // Ne pas confondre avec « toute route permise a une entree », qui est
    // faux : `/collection` et `/production` lisent la meme donnee,
    // presentee pour deux metiers. Un responsable n'a pas besoin des deux.

    /// Present dans l'ecran Compte de tous les profils, sans exception.
    ///
    /// Guide, aide, a propos et legal n'y figurent plus : ce sont des
    /// renvois vers le site public, pas des chemins d'application.
    const common = <String>['/parametres'];

    final surfaces = <String, (AccessControl, List<String>)>{
      // UN GESTE, UN ROLE. Ces listes ne doivent presque pas se recouper :
      // ce qui s'y repete est de la consultation, jamais une action. Voir
      // la matrice de `permissions.dart`.
      'farm_operator': (
        accessFor(OrgRole.farmOperator),
        <String>[
          // Onglets : la collecte du soir, les stocks, les deux ecritures.
          '/collection', '/inventory', '/sales', '/expenses', '/account',
          // Hors onglets : les gestes de terrain qui n'ont pas trouve de
          // place, relire ses saisies, declarer une mortalite --, les
          // creances qu'il relance, le cheptel qu'il consulte, et les
          // mouvements qu'il enregistre. La sortie d'aliment vit dans
          // Stocks (ADR-034).
          '/history', '/mortality',
          '/receivables', '/livestock', '/arrivals', '/movements',
        ],
      ),
      'farm_manager': (
        accessFor(OrgRole.farmManager),
        <String>[
          // Onglets : l accueil, puis Elevage et Argent (ADR-032).
          '/home', '/livestock', '/production', '/sales', '/account',
          // Hors onglets : son stock d aliment, en lecture (ADR-032).
          '/stock-aliment',
          // Hors onglets : les mouvements de cheptel, les creances et les
          // marges, la structure qu il ouvre.
          //
          // `/collection` n y figure PLUS : la saisie lui avait ete
          // ouverte (ADR-011) puis reprise. Trois entrees ont par ailleurs
          // ete retirees du produit, pas seulement de cette liste,
          // « Accueil » (/dashboard, avec son ecran), « Indicateurs »
          // (/reports) et « Reformes » (/culling).
          '/arrivals', '/movements',
          '/receivables', '/margins', '/bilan', '/farms', '/users',
          // Atteints depuis leur onglet, pas depuis la fiche Compte :
          // l accueil mene aux depenses, Ponte mene a l historique.
          '/expenses', '/history',
        ],
      ),
      'platform_admin': (
        platformAccess,
        <String>[
          // Ses quatre responsabilites, plus le repere commun. Ni `/users`
          // ni `/farms` : ce sont les ecrans d'une organisation, et il
          // n'appartient a aucune (ADR-004).
          '/platform/dashboard',
          '/organizations', '/platform/farms', '/support', '/subscriptions',
          '/account',
        ],
      ),
    };

    for (final entry in surfaces.entries) {
      test(entry.key, () {
        final (access, expected) = entry.value;

        final onTabBar = tabsFor(access).map((tab) => tab.path).toSet();

        final reachable = <String>{
          ...onTabBar,
          for (final extra in extrasFor(access)) extra.path,
          // `?tab=` designe une rubrique DANS un ecran : l'ecran compte, pas
          // la rubrique.
          for (final section in AccountSections.all)
            section.path.split('?').first,
          // UN ECRAN RATTACHE A UN ONGLET S ATTEINT DEPUIS CET ONGLET, et
          // non depuis la fiche Compte. Le compter ici est ce qui permet
          // de le retirer d « Autres fonctionnalites » sans le perdre.
          for (final route in shellRoutes)
            if (route.parentTab != null &&
                onTabBar.contains(route.parentTab) &&
                access.can(route.permission))
              route.path,
        };

        expect(reachable, {...expected, ...common});
      });
    }

    test('tout chemin atteignable est une route déclarée', () {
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
            reason: '${tab.label} mène à ${tab.path}, route inconnue',
          );
        }
      }
    });

    test('tout chemin atteignable est autorisé par la matrice', () {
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

  group('Aucun accès, aucun onglet', () {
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
