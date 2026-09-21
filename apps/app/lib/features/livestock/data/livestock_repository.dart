import 'package:supabase_flutter/supabase_flutter.dart' as supabase;
import 'package:uuid/uuid.dart';

import '../domain/farm_population.dart';
import '../domain/livestock_category.dart';
import '../domain/livestock_event.dart';

/// Acces au cheptel d'une ferme, directement sur Supabase.
///
/// AUCUNE BASE LOCALE. L'application n'a qu'une source de donnees, et c'est
/// PostgreSQL (ADR-008). Sans reseau, ces methodes echouent, et les ecrans
/// le disent au lieu de faire semblant.
///
/// LA FERME PORTE LE CHEPTEL. Ni lot ni batiment : voir ADR-009.
///
/// AUCUN filtre `organization_id` n'est pose ici, et c'est delibere. Les
/// politiques RLS filtrent deja : ajouter un filtre client laisserait
/// croire que c'est lui qui protege, et masquerait une faille de policy au
/// lieu de la reveler. Le `farm_id` transmis borne le volume, il ne garde
/// aucun secret.
class LivestockRepository {
  const LivestockRepository(this._client, {Uuid uuid = const Uuid()})
    : _uuid = uuid;

  final supabase.SupabaseClient _client;
  final Uuid _uuid;

  // -------------------------------------------------------------------
  // Lecture
  // -------------------------------------------------------------------

  /// Effectif d'une ferme, par categorie.
  ///
  /// Lu depuis la vue `farm_populations`, qui reconstruit la somme depuis
  /// les evenements. Refaire ce calcul dans l'application donnerait deux
  /// implementations de la meme regle -- et un jour, deux resultats.
  ///
  /// UNE LIGNE PAR CATEGORIE, et non plus une par ferme : lire une seule
  /// ligne echouerait des qu'une ferme eleve des poussins (ADR-021). Une
  /// ferme sans aucun evenement n'en rend aucune, ce qui est un effectif de
  /// zero, pas une erreur.
  Future<FarmPopulation> population(String farmId) async {
    final rows = await _client
        .from('farm_populations')
        .select()
        .eq('farm_id', farmId);

    return FarmPopulation.fromRows(farmId, rows);
  }

  /// Evenements d'une ferme, du plus recent au plus ancien.
  Future<List<LivestockEvent>> events(String farmId, {int limit = 50}) async {
    final rows = await _client
        .from('livestock_events')
        .select()
        .eq('farm_id', farmId)
        .order('occurred_on', ascending: false)
        .limit(limit);

    return rows.map(LivestockEvent.fromRow).toList(growable: false);
  }

  // -------------------------------------------------------------------
  // Ecriture
  // -------------------------------------------------------------------

  /// Enregistre la mise en place du cheptel.
  ///
  /// `docs/architecture/ADR-003` l'exige : l'effectif initial n'est pas une
  /// colonne mais un evenement `arrival` marque `is_initial`. Une ferme
  /// sans arrivage a un effectif de zero, ce qui n'est pas « inconnu » mais
  /// « toutes les poules sont mortes ».
  ///
  /// PostgreSQL n'en accepte qu'un par ferme et par categorie : l'index
  /// `livestock_events_one_initial_per_farm_category` refuse le second.
  /// Une ferme de pondeuses qui recoit sa premiere bande de poussins a donc
  /// deux points de depart, tous les deux reels.
  Future<FarmPopulation> recordInitialArrival({
    required String organizationId,
    required String farmId,
    required LivestockCategory category,
    required int count,
    required DateTime occurredOn,
    String? breed,
    DateTime? hatchDate,
    String? notes,
  }) async {
    if (count <= 0) {
      throw ArgumentError.value(
        count,
        'count',
        'une mise en place compte au moins une poule',
      );
    }

    return _insert(
      LivestockEvent(
        id: '',
        organizationId: organizationId,
        farmId: farmId,
        category: category,
        type: LivestockEventType.arrival,
        quantity: count,
        occurredOn: productionDay(occurredOn),
        operationId: _uuid.v4(),
        isInitial: true,
        breed: breed,
        hatchDate: hatchDate,
        notes: notes,
      ),
    );
  }

  /// Enregistre un mouvement de cheptel : mortalite, reforme, arrivage.
  ///
  /// Retourne l'effectif APRES la saisie. C'est la confirmation attendue :
  /// on vient de declarer trois mortalites, on veut voir l'effectif baisser
  /// de trois.
  Future<FarmPopulation> recordEvent({
    required String organizationId,
    required String farmId,
    required LivestockCategory category,
    required LivestockEventType type,
    required int quantity,
    required DateTime occurredOn,
    String? notes,
  }) {
    return _insert(
      LivestockEvent(
        id: '',
        organizationId: organizationId,
        farmId: farmId,
        category: category,
        type: type,
        quantity: quantity,
        occurredOn: productionDay(occurredOn),
        operationId: _uuid.v4(),
        notes: notes,
      ),
    );
  }

  /// Enregistre les deux cotes d'un transfert entre fermes.
  ///
  /// UN TRANSFERT N'EST PAS UN EVENEMENT, C'EN EST DEUX -- un depart et
  /// une arrivee, dans deux fermes. Les ecrire separement laisserait un
  /// envoi jamais recu invisible : l'effectif de l'organisation baisserait
  /// sans que personne puisse dire ou sont passees les poules.
  /// `record_farm_transfer` les cree ensemble ou pas du tout.
  ///
  /// L'`operation_id` VIENT DU CLIENT et sert de garde au rejeu : touche
  /// deux fois, ou reessaye apres une coupure, le meme identifiant rend le
  /// transfert deja enregistre au lieu d'en creer un second.
  ///
  /// UNE BETE GARDE SA CATEGORIE EN CHANGEANT DE FERME. Des poussins
  /// envoyes arrivent poussins, et le serveur ne compte que cette categorie
  /// pour refuser un envoi superieur a ce qui est present.
  Future<FarmPopulation> recordTransfer({
    required String fromFarmId,
    required String toFarmId,
    required LivestockCategory category,
    required int quantity,
    required DateTime occurredOn,
    String? notes,
  }) async {
    await _client.rpc<dynamic>(
      'record_farm_transfer',
      params: <String, dynamic>{
        'p_from_farm': fromFarmId,
        'p_to_farm': toFarmId,
        'p_quantity': quantity,
        'p_occurred_on': asDate(productionDay(occurredOn)),
        'p_operation_id': _uuid.v4(),
        'p_notes': notes,
        'p_category': category.wireName,
      },
    );

    return population(fromFarmId);
  }

  /// Fait passer des poussins en pondeuses.
  ///
  /// UN GESTE, JAMAIS UN AGE. Seul l'eleveur sait combien de poussins ont
  /// survecu jusqu'a la ponte. `record_laying_start` ecrit les deux cotes
  /// ensemble -- une sortie cote poussins, une entree cote pondeuses -- et
  /// refuse d'en mettre en ponte plus qu'il n'y en a, ce jour-la ou apres.
  /// C'est le seul chemin : la base refuse l'insertion directe.
  ///
  /// [operationId] se garde d'un essai a l'autre : l'ecran le fixe a
  /// l'ouverture, pour qu'un reessai apres coupure rende la mise en ponte
  /// deja enregistree au lieu d'en creer une seconde.
  Future<FarmPopulation> recordLayingStart({
    required String farmId,
    required int quantity,
    required DateTime occurredOn,
    required String operationId,
    String? notes,
  }) async {
    await _client.rpc<dynamic>(
      'record_laying_start',
      params: <String, dynamic>{
        'p_farm_id': farmId,
        'p_quantity': quantity,
        'p_occurred_on': asDate(productionDay(occurredOn)),
        'p_operation_id': operationId,
        'p_notes': notes,
      },
    );

    return population(farmId);
  }

  /// Une cle d'idempotence neuve, pour un ecran qui s'ouvre.
  String newOperationId() => _uuid.v4();

  Future<FarmPopulation> _insert(LivestockEvent event) async {
    await _client.from('livestock_events').insert(event.toPayload());
    return population(event.farmId);
  }
}
