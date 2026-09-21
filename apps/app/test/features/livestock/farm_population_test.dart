import 'package:flutter_test/flutter_test.dart';
import 'package:wousson/features/livestock/domain/farm_population.dart';
import 'package:wousson/features/livestock/domain/livestock_category.dart';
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
  LivestockCategory category = LivestockCategory.layer,
}) {
  return LivestockEvent(
    id: 'e-${type.wireName}-$quantity-${on?.day ?? 0}',
    organizationId: 'org',
    farmId: 'ferme',
    category: category,
    type: type,
    quantity: quantity,
    occurredOn: on ?? DateTime(2026, 3, 1),
    operationId: 'op-${type.wireName}-$quantity-${on?.day ?? 0}',
    hatchDate: hatchDate,
  );
}

void main() {
  group('Vocabulaire des événements', () {
    test('les sept types de la base sont couverts', () {
      // Si PostgreSQL gagne un type d'evenement, ce test tombe et force a
      // le nommer ici plutot qu'a le laisser refuser a l'ecriture, sur le
      // terrain, apres coup.
      expect(LivestockEventType.values, hasLength(7));
      expect(LivestockEventType.values.map((t) => t.wireName).toSet(), <String>{
        'arrival',
        'mortality',
        'culling',
        'transfer_in',
        'transfer_out',
        'laying_start_out',
        'laying_start_in',
      });
    });

    test('les deux catégories de la base sont couvertes', () {
      // Miroir de `livestock_category`. Une troisieme -- la poulette -- se
      // decidera par un ADR, et ce test forcera a la nommer ici (ADR-021).
      expect(LivestockCategory.values.map((c) => c.wireName).toSet(), <String>{
        'chick',
        'layer',
      });
      for (final category in LivestockCategory.values) {
        expect(LivestockCategory.fromWire(category.wireName), category);
      }
    });

    test('une catégorie inconnue est refusée plutôt qu’ignorée', () {
      expect(
        () => LivestockCategory.fromWire('poulette'),
        throwsA(isA<ArgumentError>()),
      );
    });

    test('un type inconnu est refusé plutôt qu’ignore', () {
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
    test('chaque ligne de la vue donne sa catégorie', () {
      // On lit, on ne recalcule pas. La vue rend une ligne par categorie :
      // les deux nombres affiches sont exactement ceux que PostgreSQL a
      // sommes.
      final population = FarmPopulation.fromRows(
        'ferme-1',
        <Map<String, dynamic>>[
          <String, dynamic>{
            'farm_id': 'ferme-1',
            'category': 'layer',
            'current_count': 988,
            'last_event_on': '2026-03-14',
            'hatch_date': '2025-09-01',
          },
          <String, dynamic>{
            'farm_id': 'ferme-1',
            'category': 'chick',
            'current_count': 450,
            'last_event_on': '2026-06-20',
            'hatch_date': '2026-06-04',
          },
        ],
      );

      expect(population.farmId, 'ferme-1');
      expect(population.layers, 988);
      expect(population.chicks, 450);
      expect(population.total, 1438);
      expect(population.hasChicks, isTrue);
      expect(population.hatchDate, DateTime(2025, 9, 1));
      expect(population.chickHatchDate, DateTime(2026, 6, 4));
    });

    test('le dernier mouvement est le plus récent des deux', () {
      final population = FarmPopulation.fromRows(
        'ferme-1',
        <Map<String, dynamic>>[
          <String, dynamic>{
            'category': 'chick',
            'current_count': 450,
            'last_event_on': '2026-06-20',
          },
          <String, dynamic>{
            'category': 'layer',
            'current_count': 988,
            'last_event_on': '2026-03-14',
          },
        ],
      );

      expect(population.lastEventOn, DateTime(2026, 6, 20));
    });

    test('une ferme sans événement n’a ni effectif, ni date, ni éclosion', () {
      // Aucune ligne dans la vue : un effectif de zero, pas une erreur.
      final population = FarmPopulation.fromRows(
        'ferme-1',
        const <Map<String, dynamic>>[],
      );

      expect(population.total, 0);
      expect(population.hasChicks, isFalse);
      expect(population.lastEventOn, isNull);
      expect(population.hatchDate, isNull);
    });

    test('une ferme de pondeuses seules ne propose pas de choix', () {
      final population = FarmPopulation.fromRows(
        'ferme-1',
        <Map<String, dynamic>>[
          <String, dynamic>{'category': 'layer', 'current_count': 800},
        ],
      );

      expect(population.hasChicks, isFalse);
      expect(population.countOf(LivestockCategory.layer), 800);
      expect(population.countOf(LivestockCategory.chick), 0);
    });
  });

  group('Age du cheptel', () {
    test('se compte depuis l’éclosion', () {
      // Un taux de ponte ne s interprete qu a un age donne : 60 % a 25
      // semaines est faible, a 75 semaines c est normal.
      final population = FarmPopulation(
        farmId: 'ferme-1',
        layers: 800,
        hatchDate: DateTime(2026, 1, 1),
      );

      expect(population.ageInWeeksAt(DateTime(2026, 3, 5)), 9);
    });

    test('sans éclosion connue, l’age n’existe pas', () {
      // On ne devine pas un age : un age invente ferait mal juger un taux
      // de ponte, ce qui est pire que ne rien afficher.
      const population = FarmPopulation(farmId: 'ferme-1', layers: 800);

      expect(population.ageInWeeksAt(DateTime(2026, 3, 5)), isNull);
    });

    test('une date antérieure à l’éclosion n’est pas un age', () {
      final population = FarmPopulation(
        farmId: 'ferme-1',
        layers: 800,
        hatchDate: DateTime(2026, 3, 1),
      );

      expect(population.ageInWeeksAt(DateTime(2026, 2, 1)), isNull);
    });
  });

  group('Taux de ponte', () {
    test('œufs produits / pondeuses présentes x 100', () {
      const population = FarmPopulation(farmId: 'ferme-1', layers: 500);

      expect(population.layingRate(425), closeTo(85, 0.001));
    });

    test('les poussins ne sont jamais au dénominateur', () {
      // LE DEFAUT QUE L'ADR-021 CORRIGE. 500 poussins de plus feraient
      // tomber le taux de 85 % a 42,5 % sans qu'une pondeuse ait change.
      const population = FarmPopulation(
        farmId: 'ferme-1',
        layers: 500,
        chicks: 500,
      );

      expect(population.layingRate(425), closeTo(85, 0.001));
    });

    test('une poussinière n’a pas de taux de ponte', () {
      // Des poussins et aucune pondeuse : pas « 0 % », qui serait une
      // alerte, mais rien, parce qu'aucune bete n'est censee pondre.
      const population = FarmPopulation(farmId: 'ferme-1', chicks: 300);

      expect(population.layingRate(0), isNull);
    });

    test('sans poule, le taux n’existe pas — il ne vaut pas zéro', () {
      // Afficher « 0 % » laisserait croire a une catastrophe alors qu il
      // n y a simplement aucune poule. Et diviser par zero donnerait un
      // infini, qui traverserait l interface jusqu a l ecran.
      const population = FarmPopulation(farmId: 'ferme-1');

      expect(population.layingRate(0), isNull);
    });
  });

  group('Charge utile envoyée au serveur', () {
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

    test('la clé d’idempotence part avec la saisie', () {
      // Le reseau peut couper apres que le serveur a ecrit mais avant que
      // la reponse arrive. Sans cette cle, le reessai creerait un doublon
      // de mortalite -- et fausserait l effectif.
      final payload = event(LivestockEventType.mortality, 3).toPayload();

      expect(payload['operation_id'], isNotNull);
    });

    test('la catégorie part avec la saisie', () {
      // Colonne obligatoire, sans valeur par defaut : PostgreSQL refuserait
      // la ligne sans elle, et c'est voulu (ADR-021).
      final payload = event(
        LivestockEventType.mortality,
        3,
        category: LivestockCategory.chick,
      ).toPayload();

      expect(payload['category'], 'chick');
    });

    test('l’organisation part avec la saisie', () {
      // Colonne obligatoire, et cle de l isolation multi-tenant :
      // PostgreSQL refuserait la ligne sans elle.
      final payload = event(LivestockEventType.mortality, 1).toPayload();

      expect(payload['organization_id'], 'org');
    });

    test('l’identifiant local ne part pas', () {
      // `id` est pose par PostgreSQL. L envoyer risquerait d ecraser une
      // ligne existante au lieu d en creer une.
      final payload = event(LivestockEventType.mortality, 1).toPayload();

      expect(payload.containsKey('id'), isFalse);
    });

    test('l’éclosion part avec l’arrivage', () {
      final payload = event(
        LivestockEventType.arrival,
        800,
        hatchDate: DateTime(2025, 9, 1),
      ).toPayload();

      expect(payload['hatch_date'], '2025-09-01');
    });

    test('une mortalité ne porte pas d’éclosion', () {
      // `livestock_events_age_is_arrival` la refuserait cote serveur : la
      // date d eclosion decrit des poules qui arrivent, pas qui meurent.
      final payload = event(LivestockEventType.mortality, 3).toPayload();

      expect(payload.containsKey('hatch_date'), isFalse);
    });
  });

  group('Une quantité est strictement positive', () {
    test('zéro est refusé', () {
      // Le sens vit dans le type, pas dans le signe. Une quantite negative
      // passerait inapercue et fausserait l effectif sans erreur visible.
      expect(
        () => event(LivestockEventType.mortality, 0),
        throwsAssertionError,
      );
    });

    test('une quantité négative est refusée', () {
      expect(() => event(LivestockEventType.arrival, -5), throwsAssertionError);
    });
  });
}
