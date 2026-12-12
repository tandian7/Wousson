import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as supabase;
import 'package:uuid/uuid.dart';

import '../../../core/i18n/l10n.dart';
import '../../inventory/domain/inventory.dart' show FeedPackaging;
import '../../livestock/domain/livestock_category.dart';
import '../../livestock/domain/livestock_event.dart' show asDate, productionDay;
import '../domain/finance.dart';
import '../domain/justificatif.dart';
import '../domain/period_closure.dart';

/// Bucket prive des justificatifs. Aucune URL permanente : l'acces passe
/// par une URL signee et temporaire.
const String justificatifsBucket = 'justificatifs';

/// Acces aux depenses, ventes, encaissements et creances.
///
/// AUCUN filtre `organization_id` : RLS filtre deja. Le `farm_id` transmis
/// borne le volume, il ne garde aucun secret.
///
/// CE QUI FIGE UNE ECRITURE EST LA CLOTURE DE SON MOIS (ADR-016), pas son
/// statut. Tant que le mois est ouvert, une depense ou une vente se corrige
/// et s'annule, confirmee comprise. Une fois le mois clos, le declencheur
/// `*_period_closed` refuse, et son message est deja lisible : le depot ne
/// le reformule pas.
///
/// Le depot ne connait pas les mois clos et ne cherche pas a les deviner :
/// [ClosureCalendar] les porte, l'ecran s'en sert pour ne pas proposer un
/// geste qui echouerait. Ce que le depot garde, c'est la seule condition
/// qu'il peut lire sur la ligne elle-meme : une contre-passee ne se
/// modifie pas.
class FinanceRepository {
  const FinanceRepository(this._client, {Uuid uuid = const Uuid()})
    : _uuid = uuid;

  final supabase.SupabaseClient _client;
  final Uuid _uuid;

  // -------------------------------------------------------------------
  // Depenses
  // -------------------------------------------------------------------

  /// Depenses d'une ferme, de la plus recente a la plus ancienne.
  ///
  /// La jointure imbriquee `attachments(id)` sert a savoir s'il y a un
  /// justificatif SANS charger les pieces : une liste de depenses n'a
  /// besoin que du compte.
  /// [month] borne la lecture a un mois : c'est ce dont le bilan mensuel a
  /// besoin, et une liste plafonnee a cent lignes ne repond pas de la meme
  /// facon selon l'activite de la ferme.
  ///
  /// [from] et [to] bornent la lecture a la periode choisie, bornes
  /// incluses, sur la date metier.
  ///
  /// [scope] filtre cote serveur : filtrer les cent dernieres lignes en
  /// cacherait de plus anciennes.
  Future<List<Expense>> expenses(
    String farmId, {
    int limit = 100,
    DateTime? month,
    DateTime? from,
    DateTime? to,
    ExpenseScope scope = ExpenseScope.all,
    bool withoutProofOnly = false,
  }) async {
    var query = _client
        .from('expenses')
        .select('*, attachments(id)')
        .eq('farm_id', farmId);

    // Filtre de PostgREST sur la relation : une dépense sans aucune pièce.
    if (withoutProofOnly) query = query.isFilter('attachments', null);

    query = switch (scope) {
      ExpenseScope.all => query,
      ExpenseScope.chicks => query.eq('livestock_category', 'chick'),
      ExpenseScope.layers => query.eq('livestock_category', 'layer'),
      ExpenseScope.shared => query.isFilter('livestock_category', null),
    };

    if (month != null) {
      final bounds = _monthBounds(month);
      query = query.gte('incurred_on', bounds.$1).lte('incurred_on', bounds.$2);
    }
    if (from != null) query = query.gte('incurred_on', asDate(from));
    if (to != null) query = query.lte('incurred_on', asDate(to));

    final rows = await query
        .order('incurred_on', ascending: false)
        .order('created_at', ascending: false)
        .limit(month == null && from == null ? limit : 1000);

    return rows.map(Expense.fromRow).toList(growable: false);
  }

  /// Depenses confirmees de la periode, par devise, pour [scope].
  ///
  /// Calculees par PostgreSQL, pas additionnees ici : la liste est
  /// plafonnee, le total ne doit pas l'etre. Pour [ExpenseScope.all], le
  /// chiffre egale celui de `finance_by_period`, et un test base le
  /// verifie.
  Future<List<CurrencyTotal>> expenseTotals(
    String farmId, {
    required DateTime from,
    required DateTime to,
    ExpenseScope scope = ExpenseScope.all,
  }) async {
    final rows = await _client.rpc<List<dynamic>>(
      'expense_totals',
      params: <String, Object?>{
        'p_farm_id': farmId,
        'p_from': asDate(from),
        'p_to': asDate(to),
        'p_scope': scope.wireName,
      },
    );
    return rows
        .cast<Map<String, dynamic>>()
        .map(CurrencyTotal.fromRow)
        .toList(growable: false);
  }

  /// Premier et dernier jour du mois, au format attendu par PostgreSQL.
  ///
  /// Le dernier jour se calcule comme « jour 0 du mois suivant » : ecrire
  /// une table des longueurs de mois donnerait un fevrier faux une annee
  /// sur quatre.
  static (String, String) _monthBounds(DateTime month) {
    final first = DateTime(month.year, month.month);
    final last = DateTime(month.year, month.month + 1, 0);
    return (asDate(first), asDate(last));
  }

  Future<Expense> createExpense({
    required String organizationId,
    required String farmId,
    required ExpenseCategory category,
    required double amount,
    required String currency,
    required DateTime incurredOn,
    String? supplier,
    String? description,
    LivestockCategory? livestockCategory,
    // CONFIRMEE PAR DEFAUT, comme une vente : elle reste corrigeable
    // jusqu'a la cloture de son mois (ADR-016).
    FinancialStatus status = FinancialStatus.confirmed,
  }) async {
    if (amount <= 0) {
      throw ArgumentError.value(
        amount,
        'amount',
        'une dépense porte un montant strictement positif',
      );
    }

    final created = await _client
        .from('expenses')
        .insert(
          Expense(
            id: '',
            organizationId: organizationId,
            farmId: farmId,
            category: category,
            amount: amount,
            currency: currency,
            incurredOn: productionDay(incurredOn),
            operationId: _uuid.v4(),
            status: status,
            supplier: supplier,
            description: description,
            livestockCategory: livestockCategory,
          ).toPayload(),
        )
        .select('*, attachments(id)')
        .single();

    return Expense.fromRow(created);
  }

  /// Corrige une depense.
  ///
  /// Possible tant que le mois de la depense est ouvert. Une contre-passee
  /// fait exception : sa contrepartie en depend, et la policy la refuse.
  /// On le dit ici plutot que de rendre « zero ligne modifiee », qui ne
  /// s'explique pas.
  ///
  /// [livestockCategory] : `null` n'y touche pas, `(value: null)` rend la
  /// depense commune.
  Future<Expense> updateExpense(
    Expense expense, {
    ExpenseCategory? category,
    double? amount,
    DateTime? incurredOn,
    String? supplier,
    String? description,
    ({LivestockCategory? value})? livestockCategory,
  }) async {
    if (!expense.isEditable) {
      throw FinanceEntryLocked(currentL10n.finEntryLockedExpense);
    }

    final updated = await _client
        .from('expenses')
        .update(<String, Object?>{
          if (category != null) 'category': category.wireName,
          'amount': ?amount,
          if (incurredOn != null)
            'incurred_on': asDate(productionDay(incurredOn)),
          'supplier': ?supplier,
          'description': ?description,
          if (livestockCategory != null)
            'livestock_category': livestockCategory.value?.wireName,
        })
        .eq('id', expense.id)
        .select('*, attachments(id)')
        .single();

    return Expense.fromRow(updated);
  }

  /// Un achat d'aliment : la depense confirmee et son entree de stock, dans
  /// une transaction (ADR-036). Le serveur convertit et fixe la devise.
  ///
  /// [operationId] se garde d'un essai a l'autre : le rejeu rend la depense
  /// deja ecrite, jamais une seconde entree.
  Future<Expense> recordFeedPurchase({
    required String farmId,
    required String itemId,
    required double amount,
    required DateTime incurredOn,
    required FeedPackaging packaging,
    required String operationId,
    LivestockCategory? livestockCategory,
    String? supplier,
    String? description,
  }) async {
    final result = await _client.rpc<Map<String, dynamic>>(
      'record_feed_purchase',
      params: <String, Object?>{
        'p_farm_id': farmId,
        'p_item_id': itemId,
        'p_amount': amount,
        'p_incurred_on': asDate(productionDay(incurredOn)),
        ...packaging.toParams(),
        'p_operation_id': operationId,
        'p_livestock_category': livestockCategory?.wireName,
        'p_supplier': supplier,
        'p_description': description,
      },
    );
    return _expense(result['expense_id'] as String);
  }

  /// Corrige un achat d'aliment. Une quantite differente ecrit la
  /// difference en stock ; le seul montant n'y touche pas.
  Future<Expense> correctFeedPurchase(
    Expense expense, {
    required double amount,
    required DateTime incurredOn,
    required FeedPackaging packaging,
    required String reason,
    required String operationId,
    LivestockCategory? livestockCategory,
    String? supplier,
    String? description,
  }) async {
    await _client.rpc<Map<String, dynamic>>(
      'correct_feed_purchase',
      params: <String, Object?>{
        'p_expense_id': expense.id,
        'p_amount': amount,
        'p_incurred_on': asDate(productionDay(incurredOn)),
        ...packaging.toParams(),
        'p_reason': reason,
        'p_operation_id': operationId,
        'p_livestock_category': livestockCategory?.wireName,
        'p_supplier': supplier,
        'p_description': description,
      },
    );
    return _expense(expense.id);
  }

  /// Annule un achat d'aliment, une fois et sans retour : le stock rend ce
  /// que la depense a fait entrer. Refuse si c'est deja consomme.
  Future<Expense> cancelFeedPurchase(
    Expense expense, {
    required String reason,
    required String operationId,
  }) async {
    await _client.rpc<Map<String, dynamic>>(
      'cancel_feed_purchase',
      params: <String, Object?>{
        'p_expense_id': expense.id,
        'p_reason': reason,
        'p_operation_id': operationId,
      },
    );
    return _expense(expense.id);
  }

  Future<Expense> _expense(String id) async => Expense.fromRow(
    await _client
        .from('expenses')
        .select('*, attachments(id)')
        .eq('id', id)
        .single(),
  );

  /// Arrete une depense : elle entre dans les marges et le cout par
  /// alveole. Elle reste corrigeable jusqu'a la cloture de son mois.
  Future<Expense> confirmExpense(Expense expense) =>
      _setExpenseStatus(expense.id, FinancialStatus.confirmed);

  /// Sort une depense des comptes SANS l'effacer.
  ///
  /// C'EST LE « SUPPRIMER » DE CE PRODUIT, et la difference est assumee :
  /// `docs/finance-billing.md` interdit la suppression physique d'une
  /// transaction, et aucune des trois tables n'a de policy `delete`. La
  /// ligne quitte tous les totaux, elle reste au journal avec son auteur.
  Future<Expense> cancelExpense(Expense expense) =>
      _setExpenseStatus(expense.id, FinancialStatus.cancelled);

  /// Remet une depense annulee dans les comptes.
  ///
  /// Une annulation se rattrape : sans cela, un clic de trop couterait une
  /// ressaisie complete. Elle revient CONFIRMEE, on ne sait pas si elle
  /// etait brouillon avant, et la remettre en brouillon la sortirait des
  /// totaux sans le dire.
  Future<Expense> restoreExpense(Expense expense) =>
      _setExpenseStatus(expense.id, FinancialStatus.confirmed);

  Future<Expense> _setExpenseStatus(
    String expenseId,
    FinancialStatus status,
  ) async {
    final updated = await _client
        .from('expenses')
        .update(<String, Object?>{'status': status.wireName})
        .eq('id', expenseId)
        .select('*, attachments(id)')
        .single();

    return Expense.fromRow(updated);
  }

  // -------------------------------------------------------------------
  // Justificatifs
  // -------------------------------------------------------------------

  /// Depose un justificatif et le rattache a une depense.
  ///
  /// DEUX ECRITURES : le fichier dans Storage, puis la ligne
  /// `attachments`. Si la seconde echoue, le fichier reste orphelin, on
  /// le retire alors, faute de quoi il occuperait le bucket sans qu'aucun
  /// ecran ne puisse le montrer ni le supprimer.
  ///
  /// Le chemin commence par l'organisation : c'est lui que les politiques
  /// Storage comparent.
  Future<void> attachToExpense({
    required String organizationId,
    required String expenseId,
    required String fileName,
    required Uint8List bytes,
    String? mimeType,
  }) async {
    if (isJustificatifTooLarge(bytes.length)) {
      throw JustificatifTooLarge(bytes.length);
    }

    final path = '$organizationId/expenses/$expenseId/${_uuid.v4()}-$fileName';

    await _client.storage
        .from(justificatifsBucket)
        .uploadBinary(
          path,
          bytes,
          fileOptions: supabase.FileOptions(contentType: mimeType),
        );

    try {
      await _client.from('attachments').insert(<String, Object?>{
        'organization_id': organizationId,
        'expense_id': expenseId,
        'storage_path': path,
        'file_name': fileName,
        'operation_id': _uuid.v4(),
        'mime_type': ?mimeType,
        'size_bytes': bytes.length,
      });
    } on Object {
      // Si ce retrait échoue aussi, le balayage s'en chargera.
      await _removeFileQuietly(path);
      rethrow;
    }
  }

  /// Retire un justificatif : la ligne d'abord, qui porte les contrôles et
  /// l'audit, puis le fichier, que le bucket ne lâche qu'une fois sa ligne
  /// partie.
  Future<void> removeAttachment(String attachmentId) async {
    final deleted = await _client
        .from('attachments')
        .delete()
        .eq('id', attachmentId)
        .select('storage_path');

    // RLS ne lève rien sur un delete refusé : il touche zéro ligne.
    if (deleted.isEmpty) {
      throw const JustificatifNotRemovable();
    }

    await _removeFileQuietly(deleted.first['storage_path'] as String);
  }

  /// Retire les fichiers du dossier de la dépense qu'aucune ligne ne
  /// désigne. Au mieux : un échec laisse l'orphelin au prochain passage.
  Future<void> _sweepOrphans(
    String organizationId,
    String expenseId,
    Set<String> attachedPaths,
  ) async {
    final folder = '$organizationId/expenses/$expenseId';
    try {
      final files = await _client.storage
          .from(justificatifsBucket)
          .list(path: folder);
      final orphans = orphanFileNames(
        files: [
          for (final f in files)
            StoredFile(
              name: f.name,
              createdAt: DateTime.tryParse(f.createdAt ?? ''),
            ),
        ],
        attachedNames: {for (final p in attachedPaths) p.split('/').last},
        now: DateTime.now().toUtc(),
      );
      if (orphans.isEmpty) return;
      await _client.storage.from(justificatifsBucket).remove(<String>[
        for (final name in orphans) '$folder/$name',
      ]);
    } on Object catch (error) {
      debugPrint('Balayage des justificatifs : $error');
    }
  }

  Future<void> _removeFileQuietly(String path) async {
    try {
      await _client.storage.from(justificatifsBucket).remove(<String>[path]);
    } on Object catch (error) {
      debugPrint('Retrait du fichier $path : $error');
    }
  }

  /// Justificatifs d'une depense, avec une URL signee et temporaire.
  ///
  /// Le bucket est prive : sans signature, aucun de ces fichiers n'est
  /// lisible. L'URL expire, ce qui evite qu'un lien copie dans une
  /// conversation reste ouvert indefiniment.
  ///
  /// Le chargement balaie les orphelins du dossier au passage (ADR-048).
  Future<List<AttachmentLink>> expenseAttachments(
    String organizationId,
    String expenseId,
  ) async {
    final rows = await _client
        .from('attachments')
        .select()
        .eq('expense_id', expenseId)
        .order('created_at');

    await _sweepOrphans(organizationId, expenseId, {
      for (final row in rows) row['storage_path'] as String,
    });

    final links = <AttachmentLink>[];
    for (final row in rows) {
      final path = row['storage_path'] as String;
      final url = await _client.storage
          .from(justificatifsBucket)
          .createSignedUrl(path, 3600);

      links.add(
        AttachmentLink(
          id: row['id'] as String,
          fileName: row['file_name'] as String,
          signedUrl: url,
        ),
      );
    }
    return links;
  }

  // -------------------------------------------------------------------
  // Ventes
  // -------------------------------------------------------------------

  Future<List<Sale>> sales(
    String farmId, {
    int limit = 100,
    DateTime? month,
    DateTime? from,
    DateTime? to,
  }) async {
    var query = _client.from('sales').select().eq('farm_id', farmId);

    if (month != null) {
      final bounds = _monthBounds(month);
      query = query.gte('occurred_on', bounds.$1).lte('occurred_on', bounds.$2);
    }
    if (from != null) query = query.gte('occurred_on', asDate(from));
    if (to != null) query = query.lte('occurred_on', asDate(to));

    final rows = await query
        .order('occurred_on', ascending: false)
        .order('created_at', ascending: false)
        .limit(month == null && from == null ? limit : 1000);

    return rows.map(Sale.fromRow).toList(growable: false);
  }

  /// Enregistre une vente.
  ///
  /// LE CLIENT EST SAISI ICI, pas choisi dans une liste : il n'y a pas de
  /// referentiel clients. Un acheteur de marche ne revient pas forcement, et
  /// l'obliger a exister avant la vente ajouterait un ecran au geste le plus
  /// frequent du gestionnaire.
  ///
  /// CONFIRMEE PAR DEFAUT, contrairement a une depense. Une vente est un
  /// fait constate au comptoir, pas une piece a relire : la laisser en
  /// brouillon la tiendrait hors du chiffre d'affaires et hors des
  /// creances, donc invisible la ou on la cherche.
  /// Enregistre une vente et son règlement dans une transaction (ADR-049).
  ///
  /// `record_sale` refuse une vente qui laisse un reste dû sans [contactId].
  /// Avec une fiche, le serveur recopie son nom et son téléphone : ce que
  /// l'écran envoie dans [customerName] ne sert qu'à une vente sans fiche.
  /// [operationId] rend le geste rejouable sans doublon.
  Future<Sale> createSale({
    required String farmId,
    required SaleType type,
    required double quantity,
    required String unit,
    required double unitPrice,
    required DateTime occurredOn,
    required String operationId,
    String? contactId,
    String? customerName,
    String? customerPhone,
    int? culledCount,
    double paidAmount = 0,
    PaymentMethod paymentMethod = PaymentMethod.cash,
  }) async {
    if (quantity <= 0) {
      throw ArgumentError.value(
        quantity,
        'quantity',
        'une vente porte une quantité strictement positive',
      );
    }
    if (unitPrice < 0) {
      throw ArgumentError.value(
        unitPrice,
        'unitPrice',
        'un prix unitaire n’est jamais négatif',
      );
    }

    final result = await _client.rpc<Map<String, dynamic>>(
      'record_sale',
      params: <String, Object?>{
        'p_farm_id': farmId,
        'p_sale_type': type.wireName,
        'p_quantity': quantity,
        'p_unit': unit,
        'p_unit_price': unitPrice,
        'p_occurred_on': asDate(productionDay(occurredOn)),
        'p_operation_id': operationId,
        'p_contact_id': contactId,
        'p_customer_name': customerName,
        'p_customer_phone': customerPhone,
        'p_culled_count': type == SaleType.cullHens ? culledCount : null,
        'p_paid_amount': paidAmount,
        'p_payment_method': paymentMethod.wireName,
      },
    );

    final row = await _client
        .from('sales')
        .select()
        .eq('id', result['sale_id'] as String)
        .single();
    return Sale.fromRow(row);
  }

  /// Oeufs vendables d'une ferme a une date (ADR-046).
  Future<int> eggStock(String farmId, DateTime day) async {
    final result = await _client.rpc<dynamic>(
      'egg_stock',
      params: <String, Object?>{
        'p_farm_id': farmId,
        'p_on_date': asDate(productionDay(day)),
      },
    );
    return (result as num?)?.toInt() ?? 0;
  }

  /// Corrige une vente.
  ///
  /// LE SERVEUR PEUT REFUSER MEME DANS UN MOIS OUVERT :
  /// `app.guard_sale_covers_payments` interdit de faire descendre une vente
  /// sous ce qui a deja ete encaisse. Son message nomme les deux montants,
  /// et `describeFailure` le laisse passer tel quel.
  Future<Sale> updateSale(
    Sale sale, {
    SaleType? type,
    double? quantity,
    String? unit,
    double? unitPrice,
    DateTime? occurredOn,
    String? customerName,
    String? customerPhone,
    String? notes,
    int? culledCount,
    ({String? id})? contact,
  }) async {
    if (!sale.isEditable) {
      throw FinanceEntryLocked(currentL10n.finEntryLockedSale);
    }
    if (quantity != null && quantity <= 0) {
      throw ArgumentError.value(
        quantity,
        'quantity',
        'une vente porte une quantité strictement positive',
      );
    }
    if (unitPrice != null && unitPrice < 0) {
      throw ArgumentError.value(
        unitPrice,
        'unitPrice',
        'un prix unitaire n’est jamais négatif',
      );
    }

    final updated = await _client
        .from('sales')
        .update(<String, Object?>{
          if (type != null) 'sale_type': type.wireName,
          'quantity': ?quantity,
          'unit': ?unit,
          'unit_price': ?unitPrice,
          if (occurredOn != null)
            'occurred_on': asDate(productionDay(occurredOn)),
          'customer_name': ?customerName,
          'customer_phone': ?customerPhone,
          if (contact != null) 'contact_id': contact.id,
          'notes': ?notes,
          'culled_count': ?culledCount,
        })
        .eq('id', sale.id)
        .select()
        .single();

    return Sale.fromRow(updated);
  }

  /// Sort une vente des comptes sans l'effacer, avec ses reglements
  /// (ADR-059). Le serveur annule les deux dans une transaction ; un second
  /// appel sur une vente deja annulee ne fait rien.
  Future<Sale> cancelSale(Sale sale) async {
    await _client.rpc<dynamic>(
      'cancel_sale',
      params: <String, Object?>{'p_sale_id': sale.id},
    );
    final row = await _client.from('sales').select().eq('id', sale.id).single();
    return Sale.fromRow(row);
  }

  /// Remet la vente dans les comptes, sans ses reglements : elle redevient
  /// due, et l'argent recu se ressaisit (ADR-059).
  Future<Sale> restoreSale(Sale sale) =>
      _setSaleStatus(sale.id, FinancialStatus.confirmed);

  Future<Sale> _setSaleStatus(String saleId, FinancialStatus status) async {
    final updated = await _client
        .from('sales')
        .update(<String, Object?>{'status': status.wireName})
        .eq('id', saleId)
        .select()
        .single();

    return Sale.fromRow(updated);
  }

  // -------------------------------------------------------------------
  // Cloture mensuelle
  // -------------------------------------------------------------------

  /// Mois deja arretes pour cette ferme.
  ///
  /// Lu par TOUS LES ROLES : c'est ce qui permet a un ecran de saisie de
  /// dire « septembre est cloture » avant qu'une saisie ne parte se faire
  /// refuser.
  Future<ClosureCalendar> closures(String farmId) async {
    final rows = await _client
        .from('period_closures')
        .select()
        .eq('farm_id', farmId)
        .order('period_month', ascending: false);

    return ClosureCalendar.of(rows.map(PeriodClosure.fromRow));
  }

  /// Arrete un mois revolu. Reserve au responsable, sans reouverture.
  ///
  /// IDEMPOTENTE. Deux appareils qui cloturent le meme mois obtiennent la
  /// meme reponse ; [ClosureOutcome.alreadyClosed] distingue celui qui a
  /// prononce de celui qui a retrouve une cloture faite.
  Future<ClosureOutcome> closePeriod({
    required String farmId,
    required DateTime month,
    String? note,
  }) async {
    final trimmed = note?.trim();

    final result = await _client.rpc<Map<String, dynamic>>(
      'close_period',
      params: <String, Object?>{
        'p_farm_id': farmId,
        'p_month': asDate(ClosureCalendar.monthOf(month)),
        'p_note': trimmed == null || trimmed.isEmpty ? null : trimmed,
      },
    );

    return ClosureOutcome(
      month: DateTime.parse(result['period_month'] as String),
      closedAt: DateTime.parse(result['closed_at'] as String),
      closedBy: result['closed_by'] as String?,
      alreadyClosed: result['already_closed'] as bool? ?? false,
    );
  }

  // -------------------------------------------------------------------
  // Encaissements et creances
  // -------------------------------------------------------------------

  /// Creances de la ferme, ventes confirmees seulement.
  ///
  /// `onlyOutstanding` filtre celles qui restent dues. C'est ce que le
  /// gestionnaire vient chercher : la liste de ce qu'il doit relancer.
  Future<List<SaleBalance>> balances(
    String farmId, {
    bool onlyOutstanding = false,
  }) async {
    var query = _client.from('sale_balances').select().eq('farm_id', farmId);
    if (onlyOutstanding) query = query.gt('outstanding_amount', 0);

    final rows = await query.order('occurred_on', ascending: false);
    return rows.map(SaleBalance.fromRow).toList(growable: false);
  }

  Future<List<Payment>> paymentsFor(String saleId) async {
    final rows = await _client
        .from('payments')
        .select()
        .eq('sale_id', saleId)
        .order('paid_on');

    return rows.map(Payment.fromRow).toList(growable: false);
  }

  /// Enregistre un reglement.
  ///
  /// LA DEVISE EST CELLE DE LA VENTE, et PostgreSQL le verrouille par une
  /// cle etrangere a trois colonnes : un reglement en euros sur une vente en
  /// francs guineens est refuse par la base, pas seulement par l'interface.
  ///
  /// Le montant n'est PAS plafonne au reste du : un client peut payer
  /// d'avance, et refuser le trop-percu obligerait a mentir sur ce qui est
  /// reellement entre en caisse.
  Future<Payment> recordPayment({
    required String organizationId,
    required String saleId,
    required double amount,
    required String currency,
    required PaymentMethod method,
    required DateTime paidOn,
    String? externalReference,
  }) async {
    if (amount <= 0) {
      throw ArgumentError.value(
        amount,
        'amount',
        'un règlement porte un montant strictement positif',
      );
    }

    final created = await _client
        .from('payments')
        .insert(
          Payment(
            id: '',
            organizationId: organizationId,
            saleId: saleId,
            amount: amount,
            currency: currency,
            method: method,
            paidOn: productionDay(paidOn),
            operationId: _uuid.v4(),
            externalReference: externalReference,
          ).toPayload(),
        )
        .select()
        .single();

    return Payment.fromRow(created);
  }
}

/// Ce que la cloture a produit.
///
/// [alreadyClosed] n'est pas un detail : « Septembre est cloture » et
/// « Septembre etait deja cloture par Mariama le 3 octobre » ne se disent
/// pas de la meme facon, et la seconde phrase evite au responsable de
/// croire qu'il vient de faire quelque chose.
@immutable
class ClosureOutcome {
  const ClosureOutcome({
    required this.month,
    required this.closedAt,
    required this.alreadyClosed,
    this.closedBy,
  });

  final DateTime month;
  final DateTime closedAt;
  final String? closedBy;
  final bool alreadyClosed;
}

/// Levee quand on tente de modifier une ecriture figee par son statut.
///
/// Ce n'est pas une erreur technique mais une regle : une contre-passee a
/// une contrepartie qui la designe, et la modifier laisserait les deux
/// moities d'une correction se contredire.
///
/// UN MOIS CLOS NE PASSE PAS PAR ICI. Le depot ne connait pas les mois
/// arretes ; c'est le declencheur serveur qui refuse, et son message est
/// deja redige pour l'exploitant.
class FinanceEntryLocked implements Exception {
  const FinanceEntryLocked(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Un justificatif et son URL temporaire.
@immutable
class AttachmentLink {
  const AttachmentLink({
    required this.id,
    required this.fileName,
    required this.signedUrl,
  });

  final String id;
  final String fileName;

  /// Expire au bout d'une heure. Un lien copie dans une conversation ne
  /// reste pas ouvert indefiniment.
  final String signedUrl;
}
