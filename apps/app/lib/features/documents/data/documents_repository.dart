import 'package:supabase_flutter/supabase_flutter.dart';

import '../domain/legal_identity.dart';

/// Lecture de l'identite legale de l'exploitation.
///
/// Le responsable la remplit et la corrige (ADR-043) par
/// `update_legal_identity`, qui journalise chaque changement.
/// `organizations_update` reste reservee a la plateforme.
class DocumentsRepository {
  const DocumentsRepository(this._client);

  final SupabaseClient _client;

  Future<LegalIdentity> legalIdentity(String organizationId) async {
    final row = await _client
        .from('organizations')
        .select(LegalIdentity.columns)
        .eq('id', organizationId)
        .single();

    return LegalIdentity.fromRow(row);
  }

  /// Enregistre la fiche de l'organisation de l'appelant. Un champ vide
  /// redevient une mention absente, « Xxxxx » sur la piece suivante.
  Future<void> updateLegalIdentity({
    required String legalName,
    required String legalForm,
    required String taxId,
    required String tradeRegister,
    required String taxRegime,
    required String address,
    required String phone,
    required String contactEmail,
  }) async {
    await _client.rpc<Object?>(
      'update_legal_identity',
      params: <String, Object?>{
        'p_legal_name': legalName,
        'p_legal_form': legalForm,
        'p_tax_id': taxId,
        'p_trade_register': tradeRegister,
        'p_tax_regime': taxRegime,
        'p_address': address,
        'p_phone': phone,
        'p_contact_email': contactEmail,
      },
    );
  }
}
