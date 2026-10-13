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

  /// L'achat d'ou vient une entree, lu avec elle. Deux cles etrangeres
  /// relient les deux tables : le nom leve l'ambiguite.
  static const String _historySelect =
      '*, expense:expenses!inventory_movements_expense_fkey('
      'id, amount, currency, supplier, status, purchase_quantity, '
      'package_count, package_size, package_unit, package_container)';

  /// Historique unifie des entrees et des sorties (ADR-036).
  ///
  /// TOUS LES FILTRES PARTENT AU SERVEUR, avant la limite. [entries] nul :
  /// les deux sens. [search] cherche dans les notes et, par [searchItemIds],
  /// dans les articles dont le nom correspond.
  Future<List<InventoryMovement>> history(
    String farmId, {
    String? itemId,
    bool? entries,
    String? search,
    Iterable<String> searchItemIds = const <String>[],
    int limit = 50,
  }) async {
    var query = _client
        .from('inventory_movements')
        .select(_historySelect)
        .eq('farm_id', farmId);
    if (itemId != null) query = query.eq('item_id', itemId);
    if (entries != null) {
      query = query.inFilter('movement_type', <String>[
        for (final type in InventoryMovementType.values)
          if (type.isEntry == entries) type.wireName,
      ]);
    }

    // Les caracteres de la syntaxe PostgREST ne passent pas dans un motif.
    final needle = search?.replaceAll(RegExp(r'[,().*%\\]'), ' ').trim() ?? '';
    if (needle.isNotEmpty) {
      final ids = searchItemIds.toList(growable: false);
      query = query.or(
        <String>[
          'notes.ilike.*$needle*',
          if (ids.isNotEmpty) 'item_id.in.(${ids.join(',')})',
        ].join(','),
      );
    }

    final rows = await query
        .order('occurred_on', ascending: false)
        .order('created_at', ascending: false)
        .limit(limit);

    return _withStatus(
      rows.map(InventoryMovement.fromRow).toList(growable: false),
    );
  }

  /// Un mouvement, ses corrections et son annulation, du plus ancien au
  /// plus recent.
  Future<List<InventoryMovement>> related(String originalId) async {
    final rows = await _client
        .from('inventory_movements')
        .select(_historySelect)
        .or(
          'id.eq.$originalId,'
          'corrects_movement_id.eq.$originalId,'
          'reverses_movement_id.eq.$originalId',
        )
        .order('created_at');
    return _withStatus(
      rows.map(InventoryMovement.fromRow).toList(growable: false),
    );
  }

  /// Le statut depend des mouvements qui designent chacun : une seconde
  /// lecture, bornee aux identifiants deja lus.
  Future<List<InventoryMovement>> _withStatus(
    List<InventoryMovement> movements,
  ) async {
    if (movements.isEmpty) return movements;
    final ids = movements.map((m) => m.id).join(',');

    final children = await _client
        .from('inventory_movements')
        .select('corrects_movement_id, reverses_movement_id')
        .or('corrects_movement_id.in.($ids),reverses_movement_id.in.($ids)');

    final corrected = <String>{};
    final cancelled = <String>{};
    for (final row in children) {
      if (row['corrects_movement_id'] case final String id) corrected.add(id);
      if (row['reverses_movement_id'] case final String id) cancelled.add(id);
    }

    return <InventoryMovement>[
      for (final m in movements)
        if (cancelled.contains(m.id))
          m.withStatus(MovementStatus.cancelled)
        else if (corrected.contains(m.id))
          m.withStatus(MovementStatus.corrected)
        else
          m,
    ];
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
    bool isOpening = false,
    StockDestination? destination,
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
              isOpening: isOpening,
              destination: destination,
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

  /// Corrige la quantite d'un mouvement manuel (ADR-036).
  ///
  /// [quantity] est la quantite reelle. Le serveur ecrit la difference avec
  /// l'effet net actuel du mouvement, corrections comprises, dans un
  /// mouvement lie : l'original reste tel qu'il a ete saisi.
  Future<void> correctMovement(
    InventoryMovement original, {
    required double quantity,
    required String reason,
    required String operationId,
  }) async {
    await _client.rpc<Map<String, dynamic>>(
      'correct_stock_movement',
      params: <String, Object?>{
        'p_movement_id': original.id,
        'p_quantity': quantity,
        'p_reason': reason,
        'p_operation_id': operationId,
      },
    );
  }

  /// Annule un mouvement manuel par l'inverse de son effet net. Une seule
  /// fois : la base refuse la seconde.
  Future<void> cancelMovement(
    InventoryMovement original, {
    required String reason,
    required String operationId,
  }) async {
    await _client.rpc<Map<String, dynamic>>(
      'cancel_stock_movement',
      params: <String, Object?>{
        'p_movement_id': original.id,
        'p_reason': reason,
        'p_operation_id': operationId,
      },
    );
  }
}
