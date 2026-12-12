import 'package:supabase_flutter/supabase_flutter.dart' as supabase;
import 'package:uuid/uuid.dart';

import '../../livestock/domain/livestock_event.dart' show asDate;
import '../domain/egg_collection.dart';

/// Levee quand une collecte existe deja pour cette ferme et ce jour.
///
/// Ce n'est pas un doublon technique mais un DESACCORD : deux personnes ont
/// compte le meme jour. On le dit plutot que de trancher.
class CollectionAlreadyRecorded implements Exception {
  const CollectionAlreadyRecorded(this.existing);

  final EggCollection? existing;

  @override
  String toString() => existing == null
      ? 'une collecte existe déjà pour ce jour'
      : 'une collecte de ${existing!.totalEggs} œufs existe déjà pour ce jour';
}

/// Acces aux collectes, directement sur Supabase.
///
/// AUCUNE BASE LOCALE : voir `docs/architecture/ADR-008`. Sans reseau, ces
/// methodes echouent, et les ecrans le disent.
///
/// UNE COLLECTE PAR FERME ET PAR JOUR : voir `docs/architecture/ADR-009`.
class CollectionsRepository {
  const CollectionsRepository(this._client, {Uuid uuid = const Uuid()})
    : _uuid = uuid;

  final supabase.SupabaseClient _client;
  final Uuid _uuid;

  /// Collectes recentes d'une ferme, de la plus recente a la plus ancienne.
  Future<List<EggCollection>> recent(String farmId, {int days = 7}) async {
    final since = productionDay(
      DateTime.now().subtract(Duration(days: days - 1)),
    );

    final rows = await _client
        .from('egg_collections')
        .select()
        .eq('farm_id', farmId)
        .gte('collection_date', asDate(since))
        .order('collection_date', ascending: false);

    return rows.map(EggCollection.fromRow).toList(growable: false);
  }

  /// Collectes d'un mois donne, de la plus recente a la plus ancienne.
  ///
  /// UN MOIS ENTIER, PAS UNE FENETRE GLISSANTE. « Les sept derniers jours »
  /// repond a « ai-je oublie quelque chose » ; « aout » repond a « qu'a
  /// donne ce mois-la », qui est la question qu'on pose en relisant.
  Future<List<EggCollection>> forMonth(String farmId, DateTime month) async {
    final from = DateTime(month.year, month.month, 1);
    // Le jour 0 du mois suivant est le dernier du mois courant, y compris
    // en fevrier et les annees bissextiles.
    final to = DateTime(month.year, month.month + 1, 0);

    final rows = await _client
        .from('egg_collections')
        .select()
        .eq('farm_id', farmId)
        .gte('collection_date', asDate(from))
        .lte('collection_date', asDate(to))
        .order('collection_date', ascending: false);

    return rows.map(EggCollection.fromRow).toList(growable: false);
  }

  /// Collecte deja enregistree pour cette ferme ce jour-la, s'il y en a une.
  ///
  /// Sert a prevenir AVANT la saisie, pas a dedoublonner apres : on
  /// l'apprend pendant qu'on a encore ses alveoles sous les yeux.
  Future<EggCollection?> collectionOn(String farmId, DateTime day) async {
    final row = await _client
        .from('egg_collections')
        .select()
        .eq('farm_id', farmId)
        .eq('collection_date', asDate(productionDay(day)))
        .maybeSingle();

    return row == null ? null : EggCollection.fromRow(row);
  }

  /// Pondeuses comptees au taux de ponte de ce jour, lues sur le serveur.
  ///
  /// La meme fonction que Ponte et l'accueil (`layers_counted_on`) : un
  /// rattrapage divise par l'effectif de sa date, pas par celui du jour.
  Future<int> layersOn(String farmId, DateTime day) async {
    final result = await _client.rpc<dynamic>(
      'layers_counted_on',
      params: <String, Object?>{
        'p_farm_id': farmId,
        'p_on_date': asDate(productionDay(day)),
      },
    );
    return (result as num?)?.toInt() ?? 0;
  }

  /// Enregistre la collecte du jour.
  ///
  /// Refuse si la ferme a deja la sienne. La regle est portee cote serveur
  /// par `egg_collections_one_per_day` ; la verifier aussi ici n'est pas
  /// une duplication de securite mais une politesse, et le serveur reste
  /// le juge en cas de course entre deux appareils.
  Future<EggCollection> record({
    required String organizationId,
    required String farmId,
    required DateTime day,
    required int trays,
    required int units,
    int broken = 0,
    String? notes,
  }) async {
    final date = productionDay(day);

    final existing = await collectionOn(farmId, date);
    if (existing != null) throw CollectionAlreadyRecorded(existing);

    final collection = EggCollection(
      id: '',
      organizationId: organizationId,
      farmId: farmId,
      collectionDate: date,
      operationId: _uuid.v4(),
      trays: trays,
      units: units,
      broken: broken,
      notes: notes,
    );

    if (collection.isEmpty) {
      throw ArgumentError.value(
        0,
        'trays/units',
        'une collecte vide est une saisie erronée, pas une journée sans ponte',
      );
    }
    if (collection.broken > collection.totalEggs) {
      throw ArgumentError.value(
        collection.broken,
        'broken',
        'on ne peut pas casser plus d œufs qu’on n’en a ramassés',
      );
    }

    try {
      final created = await _client
          .from('egg_collections')
          .insert(collection.toPayload())
          .select()
          .single();

      return EggCollection.fromRow(created);
    } on supabase.PostgrestException catch (error) {
      // 23505 : une autre saisie a gagne la course entre notre lecture et
      // notre ecriture. Le serveur tranche, et il a raison de le faire.
      if (error.code == '23505') {
        throw CollectionAlreadyRecorded(await collectionOn(farmId, date));
      }
      rethrow;
    }
  }

  /// Corrige une collecte deja enregistree.
  ///
  /// CORRIGER, PAS SUPPRIMER. 14 alveoles comptees au lieu de 15 : on
  /// reprend le chiffre. La ligne reste, avec son `operation_id`, sa date
  /// et son auteur ; seules les quantites bougent.
  ///
  /// C'est `production.update`, accordee au SEUL gestionnaire : ce role
  /// compte, ce role corrige. Le responsable qui reprendrait la saisie
  /// effacerait la trace de ce qui a reellement ete vu.
  ///
  /// Pour une collecte qui n'aurait pas du exister, voir [delete].
  Future<EggCollection> correct(
    EggCollection collection, {
    required int trays,
    required int units,
    required int broken,
    String? notes,
  }) async {
    if (trays == 0 && units == 0) {
      throw ArgumentError.value(
        0,
        'trays/units',
        'une collecte vide est une saisie erronée, pas une journée sans ponte',
      );
    }
    if (broken > trays * 30 + units) {
      throw ArgumentError.value(
        broken,
        'broken',
        'on ne peut pas casser plus d œufs qu’on n’en a ramassés',
      );
    }

    final updated = await _client
        .from('egg_collections')
        .update(<String, Object?>{
          'trays': trays,
          'units': units,
          'broken': broken,
          'notes': ?notes,
        })
        .eq('id', collection.id)
        .select()
        .single();

    return EggCollection.fromRow(updated);
  }

  /// Efface une collecte qui n'aurait pas du exister (ADR-028).
  ///
  /// La base refuse dans un mois clos ou sous abonnement echu, et
  /// `audit_log` garde ce qui a ete efface. `single()` fait echouer
  /// l'appel si aucune ligne n'est partie : un autre appareil l'a deja
  /// effacee, ou le droit manque.
  Future<void> delete(EggCollection collection) async {
    await _client
        .from('egg_collections')
        .delete()
        .eq('id', collection.id)
        .select('id')
        .single();
  }
}
