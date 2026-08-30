import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as supabase;
import 'package:uuid/uuid.dart';

import '../../livestock/domain/livestock_event.dart' show asDate, productionDay;
import '../domain/finance.dart';

/// Bucket prive des justificatifs. Aucune URL permanente : l'acces passe
/// par une URL signee et temporaire.
const String justificatifsBucket = 'justificatifs';

/// Acces aux depenses, ventes, encaissements et creances.
///
/// AUCUN filtre `organization_id` : RLS filtre deja. Le `farm_id` transmis
/// borne le volume, il ne garde aucun secret.
///
/// CE QUI EST CONFIRME EST FIGE. Les policies `expenses_update`,
/// `sales_update` et `payments_update` exigent `status = 'draft'` : une
/// ecriture confirmee ne se modifie plus, on la contre-passe. Le depot
/// n'essaie donc jamais de mettre a jour une ligne confirmee -- il le dit.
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
  Future<List<Expense>> expenses(String farmId, {int limit = 100}) async {
    final rows = await _client
        .from('expenses')
        .select('*, attachments(id)')
        .eq('farm_id', farmId)
        .order('incurred_on', ascending: false)
        .order('created_at', ascending: false)
        .limit(limit);

    return rows.map(Expense.fromRow).toList(growable: false);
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
    // BROUILLON PAR DEFAUT. Une depense confirmee ne se modifie plus : on
    // laisse le gestionnaire la relire avant de la figer.
    FinancialStatus status = FinancialStatus.draft,
  }) async {
    if (amount <= 0) {
      throw ArgumentError.value(
        amount,
        'amount',
        'une depense porte un montant strictement positif',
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
          ).toPayload(),
        )
        .select('*, attachments(id)')
        .single();

    return Expense.fromRow(created);
  }

  /// Modifie une depense EN BROUILLON.
  ///
  /// PostgreSQL refuse la mise a jour d'une depense confirmee -- la policy
  /// exige `status = 'draft'`. On le verifie ici d'abord, pour dire
  /// pourquoi plutot que de rendre « zero ligne modifiee », qui ne
  /// s'explique pas.
  Future<Expense> updateExpense(
    Expense expense, {
    ExpenseCategory? category,
    double? amount,
    DateTime? incurredOn,
    String? supplier,
    String? description,
  }) async {
    if (!expense.isEditable) {
      throw const FinanceEntryLocked(
        'Cette depense est confirmee. Elle ne se modifie plus : '
        'enregistrez une contre-ecriture.',
      );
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
        })
        .eq('id', expense.id)
        .select('*, attachments(id)')
        .single();

    return Expense.fromRow(updated);
  }

  /// Fige une depense. Elle entre alors dans les marges et le cout par
  /// alveole, et devient immuable.
  Future<Expense> confirmExpense(Expense expense) async {
    final updated = await _client
        .from('expenses')
        .update(<String, Object?>{'status': FinancialStatus.confirmed.wireName})
        .eq('id', expense.id)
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
  /// `attachments`. Si la seconde echoue, le fichier reste orphelin -- on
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
      // Le fichier n'a plus de raison d'exister : personne ne pourra le
      // retrouver. On efface avant de relancer l'erreur d'origine.
      await _client.storage.from(justificatifsBucket).remove(<String>[path]);
      rethrow;
    }
  }

  /// Justificatifs d'une depense, avec une URL signee et temporaire.
  ///
  /// Le bucket est prive : sans signature, aucun de ces fichiers n'est
  /// lisible. L'URL expire, ce qui evite qu'un lien copie dans une
  /// conversation reste ouvert indefiniment.
  Future<List<AttachmentLink>> expenseAttachments(String expenseId) async {
    final rows = await _client
        .from('attachments')
        .select()
        .eq('expense_id', expenseId)
        .order('created_at');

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

  Future<List<Sale>> sales(String farmId, {int limit = 100}) async {
    final rows = await _client
        .from('sales')
        .select()
        .eq('farm_id', farmId)
        .order('occurred_on', ascending: false)
        .order('created_at', ascending: false)
        .limit(limit);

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
  Future<Sale> createSale({
    required String organizationId,
    required String farmId,
    required SaleType type,
    required double quantity,
    required String unit,
    required double unitPrice,
    required String currency,
    required DateTime occurredOn,
    String? customerName,
    String? customerPhone,
    String? notes,
    FinancialStatus status = FinancialStatus.confirmed,
  }) async {
    if (quantity <= 0) {
      throw ArgumentError.value(
        quantity,
        'quantity',
        'une vente porte une quantite strictement positive',
      );
    }
    if (unitPrice < 0) {
      throw ArgumentError.value(
        unitPrice,
        'unitPrice',
        'un prix unitaire n est jamais negatif',
      );
    }

    final created = await _client
        .from('sales')
        .insert(
          Sale(
            id: '',
            organizationId: organizationId,
            farmId: farmId,
            type: type,
            quantity: quantity,
            unit: unit,
            unitPrice: unitPrice,
            currency: currency,
            occurredOn: productionDay(occurredOn),
            operationId: _uuid.v4(),
            status: status,
            customerName: customerName,
            customerPhone: customerPhone,
            notes: notes,
          ).toPayload(),
        )
        .select()
        .single();

    return Sale.fromRow(created);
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
        'un reglement porte un montant strictement positif',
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

/// Levee quand on tente de modifier une ecriture figee.
///
/// Ce n'est pas une erreur technique mais une regle : ce qui est confirme
/// entre dans une marge, et une marge qui change apres coup n'est plus une
/// marge.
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
