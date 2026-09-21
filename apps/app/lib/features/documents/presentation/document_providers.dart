import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../data/documents_repository.dart';
import '../domain/legal_identity.dart';

final documentsRepositoryProvider = Provider<DocumentsRepository>((ref) {
  return DocumentsRepository(ref.watch(supabaseClientProvider));
});

/// Identite legale de l'organisation courante.
///
/// `null` quand personne n'est connecte ou que l'utilisateur n'appartient a
/// aucune organisation -- l'equipe plateforme, notamment, qui n'imprime
/// aucune piece de client (ADR-004).
final legalIdentityProvider = FutureProvider<LegalIdentity?>((ref) async {
  final context = await ref.watch(userContextProvider.future);
  final organizationId = context.organizationId;
  if (organizationId == null) return null;

  return ref.watch(documentsRepositoryProvider).legalIdentity(organizationId);
});

/// Nom de la ferme, tel qu'il doit figurer sur la piece.
///
/// Lu depuis le perimetre deja charge : une piece n'a pas a declencher une
/// requete pour un nom que l'ecran affiche deja.
final documentFarmNameProvider = FutureProvider.family<String, String>((
  ref,
  farmId,
) async {
  final farms = await ref.watch(accessibleFarmsProvider.future);
  final farm = farms.where((f) => f.id == farmId).firstOrNull;

  // UNE FERME HORS PERIMETRE N'EXISTE PAS POUR CET UTILISATEUR. Plutot
  // qu'un nom invente, on echoue : la piece porterait une ferme qu'il ne
  // peut pas lire.
  if (farm == null) {
    throw StateError('Ferme inconnue dans le périmètre courant.');
  }

  return farm.name;
});
