import 'package:supabase_flutter/supabase_flutter.dart' as supabase;
import 'package:uuid/uuid.dart';

import '../domain/farm_population.dart';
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

  /// Effectif d'une ferme.
  ///
  /// Lu depuis la vue `farm_populations`, qui reconstruit la somme depuis
  /// les evenements. Refaire ce calcul dans l'application donnerait deux
  /// implementations de la meme regle -- et un jour, deux resultats.
  Future<FarmPopulation> population(String farmId) async {
    final row = await _client
        .from('farm_populations')
        .select()
        .eq('farm_id', farmId)
        .maybeSingle();

    // Une ferme sans aucun evenement n'apparait pas dans la vue. Ce n'est
    // pas une erreur : c'est un effectif de zero, qu'on nomme plutot que
    // de laisser l'ecran deviner.
    return row == null
        ? FarmPopulation(farmId: farmId, currentCount: 0)
        : FarmPopulation.fromRow(row);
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
  /// PostgreSQL n'en accepte qu'un par ferme : l'index unique
  /// `livestock_events_one_initial_per_farm` refuse le second.
  Future<FarmPopulation> recordInitialArrival({
    required String organizationId,
    required String farmId,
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
  /// Retourne l'effectif APRES la saisie. C'est la confirmation que l'agent
  /// attend : il vient de declarer trois mortalites, il veut voir
  /// l'effectif baisser de trois.
  Future<FarmPopulation> recordEvent({
    required String organizationId,
    required String farmId,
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
        type: type,
        quantity: quantity,
        occurredOn: productionDay(occurredOn),
        operationId: _uuid.v4(),
        notes: notes,
      ),
    );
  }

  Future<FarmPopulation> _insert(LivestockEvent event) async {
    await _client.from('livestock_events').insert(event.toPayload());
    return population(event.farmId);
  }
}
