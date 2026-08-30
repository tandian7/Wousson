import 'package:flutter_test/flutter_test.dart';
import 'package:wousson/features/livestock/domain/farm_population.dart';
import 'package:wousson/features/livestock/domain/livestock_event.dart';

/// L'effectif se reconstruit depuis les evenements, jamais depuis un
/// compteur. `docs/architecture/ADR-003` en fait une regle du produit.
///
/// LA FERME LE PORTE, ni lot ni batiment : voir ADR-009.
///
/// LE CALCUL N'EST PAS ICI. Il vit dans la vue PostgreSQL
/// `farm_populations`, et c'est `supabase/tests/` qui le verifie -- sur la
/// vraie base, avec les vrais evenements. L'application se contente de lire
/// ce que le serveur a calcule (ADR-008).
///
/// Ce qui reste a prouver de ce cote-ci : que le vocabulaire echange avec
/// PostgreSQL est exact, et que la lecture d'une ligne ne perd rien. Une
/// erreur a cet endroit produirait un effectif faux sans aucune erreur
/// visible.

LivestockEvent event(
  LivestockEventType type,
  int quantity, {
  DateTime? on,
  DateTime? hatchDate,
}) {
  return LivestockEvent(
    id: 'e-${type.wireName}-$quantity-${on?.day ?? 0}',
    organizationId: 'org',
    farmId: 'ferme',
    type: type,
    quantity: quantity,
    occurredOn: on ?? DateTime(2026, 3, 1),
    operationId: 'op-${type.wireName}-$quantity-${on?.day ?? 0}',
    hatchDate: hatchDate,
  );
}

void main() {
  group('Vocabulaire des evenements', () {
    test('les cinq types de la base sont couverts', () {
      // Si PostgreSQL gagne un type d'evenement, ce test tombe et force a
      // le nommer ici plutot qu'a le laisser refuser a l'ecriture, sur le
      // terrain, apres coup.
      expect(LivestockEventType.values, hasLength(5));
      expect(LivestockEventType.values.map((t) => t.wireName).toSet(), <String>{
        'arrival',
        'mortality',
        'culling',
        'transfer_in',
        'transfer_out',
      });
    });

    test('un type inconnu est refuse plutot qu ignore', () {
      // Le silence donnerait un evenement sans nature, donc un effectif
      // faux sans trace de l'incident.
      expect(
        () => LivestockEventType.fromWire('evasion'),
        throwsA(isA<ArgumentError>()),
      );
    });

    test('chaque nom de fil se relit en son type', () {
      for (final type in LivestockEventType.values) {
        expect(LivestockEventType.fromWire(type.wireName), type);
      }
    });
  });

  group('Effectif lu depuis la vue', () {
    test('la ligne de la vue est reprise telle quelle', () {
      // On lit, on ne recalcule pas. Le nombre affiche a l'eleveur est
      // exactement celui que PostgreSQL a somme.
      final population = FarmPopulation.fromRow(<String, dynamic>{
        'farm_id': 'ferme-1',
        'current_count': 988,
        'last_event_on': '2026-03-14',
        'hatch_date': '2025-09-01',
      });

      expect(population.farmId, 'ferme-1');
      expect(population.currentCount, 988);
      expect(population.lastEventOn, DateTime(2026, 3, 14));
      expect(population.hatchDate, DateTime(2025, 9, 1));
    });

    test('une ferme sans evenement n a ni date ni eclosion', () {
      final population = FarmPopulation.fromRow(<String, dynamic>{
        'farm_id': 'ferme-1',
        'current_count': 0,
        'last_event_on': null,
        'hatch_date': null,
      });

      expect(population.currentCount, 0);
      expect(population.lastEventOn, isNull);
      expect(population.hatchDate, isNull);
    });
  });

  group('Age du cheptel', () {
    test('se compte depuis l eclosion', () {
      // Un taux de ponte ne s interprete qu a un age donne : 60 % a 25
      // semaines est faible, a 75 semaines c est normal.
      final population = FarmPopulation(
        farmId: 'ferme-1',
        currentCount: 800,
        hatchDate: DateTime(2026, 1, 1),
      );

      expect(population.ageInWeeksAt(DateTime(2026, 3, 5)), 9);
    });

    test('sans eclosion connue, l age n existe pas', () {
      // On ne devine pas un age : un age invente ferait mal juger un taux
      // de ponte, ce qui est pire que ne rien afficher.
      const population = FarmPopulation(farmId: 'ferme-1', currentCount: 800);

      expect(population.ageInWeeksAt(DateTime(2026, 3, 5)), isNull);
    });

    test('une date anterieure a l eclosion n est pas un age', () {
      final population = FarmPopulation(
        farmId: 'ferme-1',
        currentCount: 800,
        hatchDate: DateTime(2026, 3, 1),
      );

      expect(population.ageInWeeksAt(DateTime(2026, 2, 1)), isNull);
    });
  });

  group('Taux de ponte', () {
    test('oeufs produits / poules presentes x 100', () {
      const population = FarmPopulation(farmId: 'ferme-1', currentCount: 500);

      expect(population.layingRate(425), closeTo(85, 0.001));
    });

    test('sans poule, le taux n existe pas — il ne vaut pas zero', () {
      // Afficher « 0 % » laisserait croire a une catastrophe alors qu il
      // n y a simplement aucune poule. Et diviser par zero donnerait un
      // infini, qui traverserait l interface jusqu a l ecran.
      const population = FarmPopulation(farmId: 'ferme-1', currentCount: 0);

      expect(population.layingRate(0), isNull);
    });
  });

  group('Charge utile envoyee au serveur', () {
    test('la date part sans heure ni fuseau', () {
      // `occurred_on` est une colonne `date`. Une saisie faite a 23 h a
      // Conakry ne doit pas basculer au lendemain en UTC : la journee de
      // production ne depend pas du fuseau.
      final payload = event(
        LivestockEventType.mortality,
        3,
        on: DateTime(2026, 3, 7, 23, 30),
      ).toPayload();

      expect(payload['occurred_on'], '2026-03-07');
    });

    test('le type part avec le nom attendu par PostgreSQL', () {
      final payload = event(LivestockEventType.transferIn, 10).toPayload();

      expect(payload['event_type'], 'transfer_in');
    });

    test('la cle d idempotence part avec la saisie', () {
      // Le reseau peut couper apres que le serveur a ecrit mais avant que
      // la reponse arrive. Sans cette cle, le reessai creerait un doublon
      // de mortalite -- et fausserait l effectif.
      final payload = event(LivestockEventType.mortality, 3).toPayload();

      expect(payload['operation_id'], isNotNull);
    });

    test('l organisation part avec la saisie', () {
      // Colonne obligatoire, et cle de l isolation multi-tenant :
      // PostgreSQL refuserait la ligne sans elle.
      final payload = event(LivestockEventType.mortality, 1).toPayload();

      expect(payload['organization_id'], 'org');
    });

    test('l identifiant local ne part pas', () {
      // `id` est pose par PostgreSQL. L envoyer risquerait d ecraser une
      // ligne existante au lieu d en creer une.
      final payload = event(LivestockEventType.mortality, 1).toPayload();

      expect(payload.containsKey('id'), isFalse);
    });

    test('l eclosion part avec l arrivage', () {
      final payload = event(
        LivestockEventType.arrival,
        800,
        hatchDate: DateTime(2025, 9, 1),
      ).toPayload();

      expect(payload['hatch_date'], '2025-09-01');
    });

    test('une mortalite ne porte pas d eclosion', () {
      // `livestock_events_age_is_arrival` la refuserait cote serveur : la
      // date d eclosion decrit des poules qui arrivent, pas qui meurent.
      final payload = event(LivestockEventType.mortality, 3).toPayload();

      expect(payload.containsKey('hatch_date'), isFalse);
    });
  });

  group('Une quantite est strictement positive', () {
    test('zero est refuse', () {
      // Le sens vit dans le type, pas dans le signe. Une quantite negative
      // passerait inapercue et fausserait l effectif sans erreur visible.
      expect(
        () => event(LivestockEventType.mortality, 0),
        throwsAssertionError,
      );
    });

    test('une quantite negative est refusee', () {
      expect(() => event(LivestockEventType.arrival, -5), throwsAssertionError);
    });
  });
}
