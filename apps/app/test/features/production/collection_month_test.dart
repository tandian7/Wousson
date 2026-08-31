import 'package:flutter_test/flutter_test.dart';
import 'package:wousson/core/identity/user_context.dart';
import 'package:wousson/features/production/presentation/collection_providers.dart';
import 'package:wousson/shared/widgets/wousson_date_field.dart';

/// Relire un mois, et rattraper une saisie ancienne.
///
/// DEUX BESOINS DISTINCTS. Rattraper une journee manquee se fait dans la
/// semaine. Saisir l'historique d'une ferme qui arrive sur Wousson, c'est
/// remonter des mois de cahier : ce n'est pas de la reconstitution de
/// memoire, c'est une reprise de donnees.
void main() {
  group('Un mois designe toujours la meme requete', () {
    test('deux jours du meme mois ne font qu une cle', () {
      final debut = FarmMonth('f1', DateTime(2026, 8, 1));
      final fin = FarmMonth('f1', DateTime(2026, 8, 31));

      // SANS CELA, LE CACHE REINTERROGE CHAQUE JOUR. La famille Riverpod
      // est indexee par cette cle : deux dates d'aout doivent la partager.
      expect(debut, fin);
      expect(debut.hashCode, fin.hashCode);
    });

    test('la date est ramenee au premier du mois', () {
      final mois = FarmMonth('f1', DateTime(2026, 8, 17));

      expect(mois.month, DateTime(2026, 8));
    });

    test('deux fermes ne partagent pas leur mois', () {
      expect(
        FarmMonth('f1', DateTime(2026, 8)),
        isNot(FarmMonth('f2', DateTime(2026, 8))),
      );
    });

    test('deux mois voisins restent distincts', () {
      expect(
        FarmMonth('f1', DateTime(2026, 8)),
        isNot(FarmMonth('f1', DateTime(2026, 9))),
      );
    });
  });

  group('Naviguer d un mois a l autre', () {
    test('janvier recule sur decembre de l annee precedente', () {
      final janvier = FarmMonth('f1', DateTime(2026, 1));

      expect(janvier.shifted(-1).month, DateTime(2025, 12));
    });

    test('decembre avance sur janvier suivant', () {
      final decembre = FarmMonth('f1', DateTime(2026, 12));

      expect(decembre.shifted(1).month, DateTime(2027, 1));
    });

    test('trois mois en arriere couvrent la reprise de donnees', () {
      final aout = FarmMonth('f1', DateTime(2026, 8));

      expect(aout.shifted(-3).month, DateTime(2026, 5));
    });
  });

  group('Les bornes d un mois', () {
    // Ce que le depot calcule pour interroger PostgreSQL. Fevrier et les
    // annees bissextiles sont la seule raison de ce test : le « jour 0 du
    // mois suivant » evite d'ecrire une table des longueurs de mois.
    DateTime dernierJour(DateTime month) =>
        DateTime(month.year, month.month + 1, 0);

    test('un mois de 31 jours', () {
      expect(dernierJour(DateTime(2026, 8)).day, 31);
    });

    test('un mois de 30 jours', () {
      expect(dernierJour(DateTime(2026, 9)).day, 30);
    });

    test('fevrier ordinaire', () {
      expect(dernierJour(DateTime(2026, 2)).day, 28);
    });

    test('fevrier bissextil', () {
      expect(dernierJour(DateTime(2028, 2)).day, 29);
    });

    test('decembre ne deborde pas sur l annee suivante', () {
      final borne = dernierJour(DateTime(2026, 12));

      expect(borne.year, 2026);
      expect(borne.month, 12);
      expect(borne.day, 31);
    });
  });

  group('La fenetre de rattrapage', () {
    // LA VRAIE FONCTION, PAS SA COPIE. Ces cas reecrivaient la formule ;
    // ils passaient donc meme si l'application calculait autre chose.
    // `backfillEarliestDay` est celle que la collecte, la mortalite et la
    // sortie d'aliment appellent toutes les trois.
    DateTime premierJourSaisissable(DateTime today, int backfillDays) =>
        backfillEarliestDay(backfillDays, from: today);

    test('sept jours ouvrent la semaine, pas huit dates', () {
      final today = DateTime(2026, 8, 31);
      final premier = premierJourSaisissable(today, 7);

      expect(premier, DateTime(2026, 8, 25));
      expect(today.difference(premier).inDays, 6);
    });

    test('le defaut de quatre-vingt-douze jours couvre trois mois', () {
      final today = DateTime(2026, 8, 31);

      expect(premierJourSaisissable(today, 92), DateTime(2026, 6, 1));
    });

    test('la fenetre traverse le changement d annee', () {
      final today = DateTime(2026, 2, 15);

      expect(premierJourSaisissable(today, 92), DateTime(2025, 11, 16));
    });

    test('la borne haute du serveur ouvre deux ans', () {
      final today = DateTime(2026, 8, 31);
      final premier = premierJourSaisissable(today, 730);

      expect(today.difference(premier).inDays, 729);
      expect(premier.year, 2024);
    });

    test('un reglage etroit reste utilisable', () {
      // SEPT EST LE MINIMUM SERVEUR. En dessous, un oubli du lundi ne se
      // rattraperait plus le lundi suivant.
      final today = DateTime(2026, 8, 31);

      expect(
        premierJourSaisissable(today, 7).isBefore(today),
        isTrue,
        reason: 'la fenetre la plus etroite doit encore ouvrir des jours',
      );
    });

    test('elle depasse largement l ancienne semaine figee', () {
      final today = DateTime(2026, 8, 31);
      final ancienneLimite = today.subtract(const Duration(days: 7));

      expect(
        premierJourSaisissable(today, 92).isBefore(ancienneLimite),
        isTrue,
        reason:
            'sept jours suffisaient a rattraper un oubli, pas a reprendre '
            'le cahier d une ferme',
      );
    });

    // LES TROIS GESTES DE L AGENT PARTAGENT LA MEME FENETRE. Il pouvait
    // rattraper la collecte du 28 sans pouvoir dater la mortalite du 28 :
    // le taux de mortalite du 28 restait faux pour toujours.
    test(
      'la meme fenetre vaut pour la collecte, la mortalite et l aliment',
      () {
        final today = DateTime(2026, 8, 31);

        // Une seule fonction est appelee par les trois feuilles : il n'y a
        // donc rien a comparer entre elles, seulement a constater que la
        // borne existe et remonte.
        expect(backfillEarliestDay(92, from: today), DateTime(2026, 6, 1));
        expect(backfillEarliestDay(30, from: today).isBefore(today), isTrue);
      },
    );

    // UNE ECRITURE COMPTABLE N A PAS LA MEME FENETRE. Un an, parce
    // qu'au-dela l'exercice est clos.
    test('les ecritures financieres remontent d un an, pas de trois mois', () {
      final today = DateTime(2026, 8, 31);

      expect(financeEarliestDay(from: today), DateTime(2025, 8, 31));
      expect(
        financeEarliestDay(
          from: today,
        ).isBefore(backfillEarliestDay(92, from: today)),
        isTrue,
      );
    });
  });

  group('Le contexte porte le reglage', () {
    test('un contexte sans organisation retombe sur le defaut', () {
      // MIEUX VAUT LA VALEUR DU SERVEUR QU UN ZERO qui interdirait toute
      // saisie. Le defaut vaut pour un contexte incomplet, pas pour un
      // choix de produit.
      const vide = UserContext.signedOut();

      expect(vide.collectionBackfillDays, 92);
    });

    test('le serveur peut resserrer la fenetre', () {
      final context = UserContext.fromJson(<String, Object?>{
        'authenticated': true,
        'user_id': 'u1',
        'organization_id': 'org-1',
        'role': 'field_agent',
        'status': 'active',
        'collection_backfill_days': 30,
        'farm_ids': <String>['farm-1'],
      });

      expect(context.collectionBackfillDays, 30);
    });

    test('une valeur absente ne vaut pas zero', () {
      final context = UserContext.fromJson(<String, Object?>{
        'authenticated': true,
        'user_id': 'u1',
        'organization_id': 'org-1',
        'role': 'field_agent',
        'status': 'active',
        'farm_ids': <String>['farm-1'],
      });

      expect(context.collectionBackfillDays, 92);
    });
  });
}
