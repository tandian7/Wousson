import 'package:flutter_test/flutter_test.dart';
import 'package:wousson/app/shell/navigation_groups.dart';
import 'package:wousson/app/shell/navigation_layout.dart';
import 'package:wousson/app/shell/shell_routes.dart';
import 'package:wousson/core/permissions/access_control.dart';
import 'package:wousson/core/permissions/access_scope.dart';
import 'package:wousson/core/permissions/roles.dart';

/// Ce que la fiche Compte propose sur telephone.
///
/// « UNE PAGE PAR FONCTIONNALITE, CA FAIT TROP. » Un responsable trouvait
/// six entrees dans « Autres fonctionnalites », dont quatre menaient a des
/// ecrans que son onglet portait deja, Creances et Marges etaient meme
/// atteignables en un geste depuis Finances.
///
/// La regle est desormais : un ecran rattache a un onglet ne figure plus
/// dans cette liste, A CONDITION que le role ait cet onglet. Ce fichier
/// fige les deux moities de la regle, parce que n'en tenir qu'une perdrait
/// des ecrans.
///
/// LE RATTACHEMENT SE DECLARE, IL NE SE DEVINE PAS. `parentTab` ne dit pas
/// « cet ecran ressemble a cet onglet », il dit « l'ecran de cet onglet y
/// mene ». Finances porte des cartes vers Creances et Marges ; Production
/// mene a l'Historique. Effectif, lui, ne montre que l'effectif : ses
/// Arrivages et Mouvements ne declarent donc aucun onglet parent, et
/// reviennent ici.
AccessControl accessFor(OrgRole role) => AccessControl(
  AccessScope(
    userId: 'u1',
    role: role,
    duties: role == OrgRole.farmOperator
        ? MemberDuty.values.toSet()
        : const <MemberDuty>{},
    organizationId: 'org',
    status: MemberStatus.active,
    farmIds: const <String>{'farm'},
  ),
);

void main() {
  group('La fiche Compte ne repete pas les onglets', () {
    test('le responsable ne garde que ce qui est ailleurs', () {
      final extras = extrasFor(
        accessFor(OrgRole.farmManager),
      ).map((tab) => tab.path).toSet();

      // Arrivages et Mouvements : l'ecran Effectif ne les propose plus,
      // c'est ici ou nulle part sur telephone.
      //
      // Creances y figure par exception declaree (`alwaysInExtras`) :
      // relancer un client est un geste qu'on va chercher, pas un chiffre
      // qu'on croise sur l'ecran Finances.
      //
      // Bilan mensuel y figure par la meme exception : arreter un mois se
      // fait une fois par mois, a une date qu'on decide (ADR-016).
      //
      // Le stock d aliment se consulte, rarement : aucun onglet (ADR-032).
      //
      // Depenses y figure aussi : l'essai du 18 novembre 2026 ne l'a
      // trouvee qu'en tapant son adresse.
      //
      // Fermes et Utilisateurs sont des ecrans de structure : aucun onglet
      // ne les porte, ils restent ici.
      expect(extras, <String>{
        '/arrivals',
        '/movements',
        '/expenses',
        '/receivables',
        '/contacts',
        '/bilan',
        '/stock-aliment',
        '/farms',
        '/users',
      });

      // Marges, elle, reste dehors : une marge se lit en passant depuis
      // Finances, elle ne se decide pas. L'asymetrie avec Creances est
      // voulue, et c'est `alwaysInExtras` qui la porte.
      expect(
        extras,
        isNot(contains('/margins')),
        reason: '/margins est atteint depuis Finances, pas depuis Compte',
      );
    });

    test('le gestionnaire garde les créances, faute d’onglet Finances', () {
      final access = accessFor(OrgRole.farmOperator);
      final onglets = tabsFor(access).map((tab) => tab.path).toSet();

      expect(
        onglets,
        isNot(contains('/finance')),
        reason: 'sans cet onglet, la règle ne doit pas s’appliquer',
      );

      expect(
        extrasFor(access).map((tab) => tab.path),
        contains('/receivables'),
        reason:
            'retirer Créances à un rôle qui n’a pas l’onglet Finances la '
            'rendrait injoignable',
      );
    });
  });

  test('rien n’est retire sans être atteignable ailleurs', () {
    // LE VRAI RISQUE DE CE NETTOYAGE. Alleger une liste est facile ; le
    // faire en perdant un ecran l'est tout autant, et ne se voit pas.
    for (final role in OrgRole.values) {
      final access = accessFor(role);
      final onTabBar = tabsFor(access).map((tab) => tab.path).toSet();
      final extras = extrasFor(access).map((tab) => tab.path).toSet();

      for (final group in groupsFor(access)) {
        for (final entry in group.entries) {
          final retire =
              !onTabBar.contains(entry.path) && !extras.contains(entry.path);
          if (!retire) continue;

          final parent = routeForPath(entry.path)?.parentTab;
          expect(
            parent,
            isNotNull,
            reason:
                '${entry.path} a disparu de la fiche Compte de '
                '${role.name} sans onglet parent',
          );
          expect(
            onTabBar,
            contains(parent),
            reason:
                '${entry.path} renvoie à $parent, absent de la barre de '
                '${role.name}',
          );
        }
      }
    }
  });
}
