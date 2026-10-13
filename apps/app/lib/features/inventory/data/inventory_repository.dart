import 'package:supabase_flutter/supabase_flutter.dart' as supabase;
import 'package:uuid/uuid.dart';

import '../../livestock/domain/livestock_category.dart';
import '../../livestock/domain/livestock_event.dart' show asDate, productionDay;
import '../domain/inventory.dart';

/// Acces aux stocks, directement sur Supabase.
///
/// AUCUN filtre `organization_id` ici : les politiques RLS filtrent deja.
/// Ajouter un filtre client laisserait croire que c'est lui qui protege, et
/// masquerait une faille de policy au lieu de la reveler.
///
/// QUI ECRIT, porte par PostgreSQL : le gestionnaire, pour tous les types
/// de mouvement. Le responsable lit.
///
/// L'application ne teste pas ces roles, elle demande une permission pour
/// afficher un bouton, et PostgreSQL tranche.
class InventoryRepository {
  const InventoryRepository(this._client, {Uuid uuid = const Uuid()})
    : _uuid = uuid;

  final supabase.SupabaseClient _client;
  final Uuid _uuid;

  // -------------------------------------------------------------------
  // Lecture
  // -------------------------------------------------------------------

  /// Articles actifs d'une ferme.
  Future<List<InventoryItem>> items(
    String farmId, {
    InventoryCategory? category,
    bool activeOnly = true,
  }) async {
    var query = _client.from('inventory_items').select().eq('farm_id', farmId);
    if (activeOnly) query = query.eq('is_active', true);
    if (category != null) query = query.eq('category', category.wireName);

    final rows = await query.order('name');
    return rows.map(InventoryItem.fromRow).toList(growable: false);
  }

  /// Niveaux courants, indexes par article.
  Future<Map<String, InventoryLevel>> levels(String farmId) async {
    final rows = await _client
        .from('inventory_levels')
        .select()
        .eq('farm_id', farmId);

    return <String, InventoryLevel>{
      for (final row in rows)
        row['item_id'] as String: InventoryLevel.fromRow(row),
    };
  }

  /// Articles et niveaux assembles, prets a afficher.
  ///
  /// DEUX REQUETES, PAS UNE JOINTURE. Un article sans aucun mouvement
  /// n'apparait pas dans la vue : une jointure interne le ferait
  /// disparaitre de l'ecran alors qu'il existe et vaut zero.
  Future<List<StockLine>> stock(
    String farmId, {
    InventoryCategory? category,
  }) async {
    final [itemRows, levelMap] = await Future.wait<Object>([
      items(farmId, category: category),
      levels(farmId),
    ]);

    final list = itemRows as List<InventoryItem>;
    final byItem = levelMap as Map<String, InventoryLevel>;

    return list
        .map((item) => StockLine(item: item, level: byItem[item.id]))
        .toList(growable: false);
  }

  /// Mouvements d'une ferme, du plus recent au plus ancien.
  ///
  /// [itemIds] restreint a plusieurs articles, l'ecran Aliment s'en sert
  /// pour ne remonter que les mouvements d'aliment. Le filtrer apres coup
  /// cote client donnerait une liste tronquee par `limit` AVANT le filtre :
  /// cinquante mouvements de materiel, et pas une seule sortie d'aliment
  /// affichee.
  ///
  /// Une liste VIDE n'est pas l'absence de filtre : elle ne designe aucun
  /// article, donc aucun mouvement. Confondre les deux afficherait tout le
  /// stock la ou l'on n'attendait rien. Meme regle pour [types].
  ///
  /// [types] et [since] partent au serveur pour la meme raison que
  /// [itemIds] : filtrer apres la limite rendrait une liste tronquee.
  Future<List<InventoryMovement>> movements(
    String farmId, {
    String? itemId,
    List<String>? itemIds,
    List<InventoryMovementType>? types,
    DateTime? since,
    int limit = 50,
  }) async {
    if (itemIds != null && itemIds.isEmpty) return const <InventoryMovement>[];
    if (types != null && types.isEmpty) return const <InventoryMovement>[];

    var query = _client
        .from('inventory_movements')
        .select()
        .eq('farm_id', farmId);
    if (itemId != null) query = query.eq('item_id', itemId);
    if (itemIds != null) query = query.inFilter('item_id', itemIds);
    if (types != null) {
      query = query.inFilter('movement_type', <String>[
        for (final type in types) type.wireName,
      ]);
    }
    if (since != null) {
      query = query.gte('occurred_on', asDate(productionDay(since)));
    }

    final rows = await query
        .order('occurred_on', ascending: false)
        .order('created_at', ascending: false)
        .limit(limit);

    return rows.map(InventoryMovement.fromRow).toList(growable: false);
  }

  /// Noms des auteurs de mouvements, indexes par identifiant.
  ///
  /// DEUX LECTURES, PAS UNE IMBRICATION. `inventory_movements.created_by`
  /// pointe vers `auth.users`, pas vers `public.profiles` : demander la
  /// jointure a PostgREST echoue sur « no relationship ». Le meme piege
  /// avait vide l'ecran Utilisateurs, voir `users_repository.dart`.
  ///
  /// L'ISOLATION RESTE CELLE DE POSTGRESQL. `profiles_select` n'ouvre que
  /// son propre profil et ceux de son organisation.
  ///
  /// Un identifiant sans profil lisible est ABSENT de la reponse, il n'y
  /// figure pas sous un nom invente : l'ecran ecrira «, ».
  Future<Map<String, String>> authors(Iterable<String> userIds) async {
    final ids = userIds.toSet().toList(growable: false);
    if (ids.isEmpty) return const <String, String>{};

    final rows = await _client
        .from('profiles')
        .select('id, full_name')
        .inFilter('id', ids);

    return <String, String>{
      for (final row in rows)
        if ((row['full_name'] as String?)?.trim().isNotEmpty ?? false)
          row['id'] as String: (row['full_name'] as String).trim(),
    };
  }

  // -------------------------------------------------------------------
  // Ecriture
  // -------------------------------------------------------------------

  /// Cree un article.
  Future<InventoryItem> createItem({
    required String organizationId,
    required String farmId,
    required String name,
    required InventoryCategory category,
    required String unit,
    double? reorderThreshold,
    double? dailyRationPerHen,
    LivestockCategory? livestockCategory,
  }) async {
    final created = await _client
        .from('inventory_items')
        .insert(
          InventoryItem(
            id: '',
            organizationId: organizationId,
            farmId: farmId,
            name: name,
            category: category,
            unit: unit,
            reorderThreshold: reorderThreshold,
            dailyRationPerHen: dailyRationPerHen,
            livestockCategory: livestockCategory,
          ).toPayload(),
        )
        .select()
        .single();

    return InventoryItem.fromRow(created);
  }

  /// Un identifiant d'operation, a garder d'un essai a l'autre.
  String newOperationId() => _uuid.v4();

  /// Enregistre un mouvement.
  ///
  /// Le cout unitaire et la devise vont ensemble : `docs/finance-billing.md`
  /// interdit un montant nu, et un domaine PostgreSQL le refuserait de toute
  /// facon. On le verifie ici pour le dire clairement plutot que de laisser
  /// remonter une erreur de contrainte.
  ///
  /// [operationId] rend l'appel rejouable : une reponse perdue suivie d'un
  /// second essai heurte `unique (organization_id, operation_id)`, et l'on
  /// rend alors la ligne deja ecrite au lieu d'une erreur (ADR-034).
  Future<InventoryMovement> recordMovement({
    required String organizationId,
    required String farmId,
    required String itemId,
    required InventoryMovementType type,
    required double quantity,
    required DateTime occurredOn,
    double? unitCost,
    String? currency,
    String? reversesMovementId,
    String? notes,
    String? operationId,
  }) async {
    if (quantity <= 0) {
      throw ArgumentError.value(
        quantity,
        'quantity',
        'le sens vient du type, jamais du signe : la quantité est positive',
      );
    }
    if ((unitCost == null) != (currency == null)) {
      throw ArgumentError.value(
        unitCost,
        'unitCost/currency',
        'un montant ne va jamais sans sa devise',
      );
    }

    final operation = operationId ?? _uuid.v4();

    try {
      final created = await _client
          .from('inventory_movements')
          .insert(
            InventoryMovement(
              id: '',
              organizationId: organizationId,
              farmId: farmId,
              itemId: itemId,
              type: type,
              quantity: quantity,
              occurredOn: productionDay(occurredOn),
              operationId: operation,
              unitCost: unitCost,
              currency: currency,
              reversesMovementId: reversesMovementId,
              notes: notes,
            ).toPayload(),
          )
          .select()
          .single();

      return InventoryMovement.fromRow(created);
    } on supabase.PostgrestException catch (error) {
      if (operationId == null || error.code != '23505') rethrow;

      final existing = await _client
          .from('inventory_movements')
          .select()
          .eq('organization_id', organizationId)
          .eq('operation_id', operationId)
          .maybeSingle();
      if (existing == null) rethrow;
      return InventoryMovement.fromRow(existing);
    }
  }

  /// Annule un mouvement par son inverse.
  ///
  /// UN MOUVEMENT NE SE MODIFIE PAS. `inventory_movements` n'a aucune policy
  /// de mise a jour : corriger une erreur, c'est ecrire le mouvement
  /// contraire, qui porte `reverses_movement_id` et laisse les deux traces.
  ///
  /// C'est ce que l'ADR-003 impose, et ce n'est pas une convention d'equipe :
  /// le SGBD refuse l'autre chemin.
  Future<InventoryMovement> reverse(
    InventoryMovement original, {
    required String reason,
  }) {
    return recordMovement(
      organizationId: original.organizationId,
      farmId: original.farmId,
      itemId: original.itemId,
      type: _opposite(original.type),
      quantity: original.quantity,
      // A LA DATE DU JOUR, pas a celle de l'original : la correction est un
      // fait d'aujourd'hui. La reporter a la date d'origine changerait
      // retroactivement un stock que quelqu'un a peut-etre deja lu.
      occurredOn: DateTime.now(),
      unitCost: original.unitCost,
      currency: original.currency,
      reversesMovementId: original.id,
      notes: reason,
    );
  }

  /// Le mouvement qui annule celui-ci.
  ///
  /// Les corrections d'inventaire servent de contraire universel : elles
  /// disent « cette ligne n'aurait pas du exister », sans pretendre qu'un
  /// achat a ete rembourse ou qu'une perte a ete retrouvee.
  static InventoryMovementType _opposite(InventoryMovementType type) =>
      type.isEntry
      ? InventoryMovementType.adjustmentOut
      : InventoryMovementType.adjustmentIn;
}
