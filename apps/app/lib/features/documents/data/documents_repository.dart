import 'package:supabase_flutter/supabase_flutter.dart';

import '../domain/legal_identity.dart';

/// Lecture de l'identite legale de l'exploitation.
///
/// UNE SEULE LECTURE, ET AUCUNE ECRITURE. Le client lit son en-tete pour
/// l'imprimer ; il ne le modifie pas. `organizations_update` est reservee a
/// l'equipe plateforme, et une methode d'ecriture ici ne produirait qu'une
/// erreur serveur au moment le plus genant.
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
}
