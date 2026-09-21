import 'package:flutter_test/flutter_test.dart';
import 'package:wousson/core/identity/user_context.dart';
import 'package:wousson/features/production/presentation/collection_providers.dart';
import 'package:wousson/shared/widgets/wousson_date_field.dart';

/// Relire un mois, et rattraper une saisie ancienne.
///
/// DEUX BESOINS DISTINCTS. Rattraper une journee manquee se fait dans la
/// semaine. Saisir l'historique d'une ferme qui arrive sur Wousson, c'est
/// remonter des mois de cahier : ce n'est pas de la reconstitution de
/// memoire, c'est une reprise de donnees. Le second n'a plus de borne
/// (ADR-015) ; c'est le serveur qui refuse l'autre bout, demain.
void main() {
  group('Un mois désigne toujours la même requête', () {
    test('deux jours du même mois ne font qu’une clé', () {
      final debut = FarmMonth('f1', DateTime(2026, 8, 1));
      final fin = FarmMonth('f1', DateTime(2026, 8, 31));

      // SANS CELA, LE CACHE REINTERROGE CHAQUE JOUR. La famille Riverpod
      // est indexee par cette cle : deux dates d'aout doivent la partager.
      expect(debut, fin);
      expect(debut.hashCode, fin.hashCode);
    });

    test('la date est ramenée au premier du mois', () {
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

  group('Naviguer d’un mois à l’autre', () {
    test('janvier recule sur décembre de l’année précédente', () {
      final janvier = FarmMonth('f1', DateTime(2026, 1));

      expect(janvier.shifted(-1).month, DateTime(2025, 12));
    });

    test('décembre avance sur janvier suivant', () {
      final decembre = FarmMonth('f1', DateTime(2026, 12));

      expect(decembre.shifted(1).month, DateTime(2027, 1));
    });

    test('trois mois en arriere couvrent la reprise de données', () {
      final aout = FarmMonth('f1', DateTime(2026, 8));

      expect(aout.shifted(-3).month, DateTime(2026, 5));
    });
  });

  group('Les bornes d’un mois', () {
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

    test('février ordinaire', () {
      expect(dernierJour(DateTime(2026, 2)).day, 28);
    });

    test('février bissextil', () {
      expect(dernierJour(DateTime(2028, 2)).day, 29);
    });

    test('décembre ne déborde pas sur l’année suivante', () {
      final borne = dernierJour(DateTime(2026, 12));

      expect(borne.year, 2026);
      expect(borne.month, 12);
      expect(borne.day, 31);
    });
  });

  group('Le calendrier de saisie', () {
    // AUCUNE LIMITE VERS LE PASSE. Le plancher n'est pas une regle metier
    // -- le serveur n'en tient plus -- mais la premiere date que
    // `showDatePicker` exige. Il doit preceder tout cahier qu'une ferme
    // puisse apporter.
    test('le plancher precede tout cahier de ferme', () {
      expect(woussonCalendarFloor, DateTime(2000));
      expect(woussonCalendarFloor.isBefore(DateTime(2018)), isTrue);
    });

    test('il ouvre bien au-delà de l’ancienne fenêtre de trois mois', () {
      final ancienneFenetre = DateTime(
        2026,
        8,
        31,
      ).difference(woussonCalendarFloor).inDays;

      expect(
        ancienneFenetre,
        greaterThan(3650),
        reason:
            'dix ans était le plafond du réglage supprime ; le calendrier '
            'doit ouvrir plus loin que ce que ce réglage permettait',
      );
    });
  });

  group('Le contexte utilisateur', () {
    test('un contexte sans organisation retombe sur le délai par défaut', () {
      const vide = UserContext.signedOut();

      expect(vide.receivableDueDays, 30);
    });

    test('le serveur décide du délai avant retard', () {
      final context = UserContext.fromJson(<String, Object?>{
        'authenticated': true,
        'user_id': 'u1',
        'organization_id': 'org-1',
        'role': 'farm_operator',
        'status': 'active',
        'receivable_due_days': 15,
        'farm_ids': <String>['farm-1'],
      });

      expect(context.receivableDueDays, 15);
    });

    // UN SERVEUR PLUS ANCIEN RENVOIE ENCORE `backfill_days`. Le champ n'a
    // plus de destinataire ; il ne doit pas empecher la lecture du reste.
    test('un champ inconnu n’empeche pas de lire le contexte', () {
      final context = UserContext.fromJson(<String, Object?>{
        'authenticated': true,
        'user_id': 'u1',
        'organization_id': 'org-1',
        'role': 'farm_operator',
        'status': 'active',
        'backfill_days': 92,
        'farm_ids': <String>['farm-1'],
      });

      expect(context.organizationId, 'org-1');
      expect(context.receivableDueDays, 30);
    });
  });
}
