import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as supabase;

import '../core/auth/auth_repository.dart';
import '../core/auth/supabase_auth_repository.dart';
import '../core/identity/user_context.dart';
import '../core/identity/user_context_repository.dart';
import '../core/permissions/access_control.dart';
import '../core/permissions/access_scope.dart';
import '../features/contacts/data/contacts_repository.dart';
import '../features/exports/data/exports_repository.dart';
import '../features/farms/data/farms_repository.dart';
import '../features/farms/domain/farm.dart';
import '../features/finance/data/finance_repository.dart';
import '../features/insights/data/insights_repository.dart';
import '../features/inventory/data/inventory_repository.dart';
import '../features/livestock/data/livestock_repository.dart';
import '../features/livestock/data/mortality_causes_repository.dart';
import '../features/onboarding/data/signup_repository.dart';
import '../features/overview/data/home_layout_repository.dart';
import '../features/production/data/collections_repository.dart';
import '../features/production/data/production_live_feed.dart';
import '../features/profile/data/account_deletion_repository.dart';
import '../features/profile/data/organization_deletion_repository.dart';
import '../features/profile/data/profile_repository.dart';
import '../features/profile/domain/deletion_request.dart';
import '../features/profile/domain/user_profile.dart';
import '../features/whatsapp/data/whatsapp_link_repository.dart';

/// Graphe de dependances de l'application.
///
/// Tout est surchargeable dans les tests : aucun de ces objets n'est
/// construit directement par un ecran.

// --- Backend ---------------------------------------------------------------

final supabaseClientProvider = Provider<supabase.SupabaseClient>((ref) {
  return supabase.Supabase.instance.client;
});

// --- Authentification -------------------------------------------------------

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return SupabaseAuthRepository(ref.watch(supabaseClientProvider));
});

/// Utilisateur courant. Emet a chaque connexion, deconnexion ou expiration.
final authUserProvider = StreamProvider<AuthUser?>((ref) {
  final repository = ref.watch(authRepositoryProvider);
  return repository.userChanges;
});

/// Vrai depuis l'ouverture d'une session par un lien de reinitialisation,
/// jusqu'au nouveau mot de passe.
///
/// Le routeur s'en sert pour retenir le porteur du lien sur l'ecran de
/// changement. Ce n'est pas une securite, la session est reelle et RLS
/// accorde ce qu'elle accorde, c'est le seul chemin qui ne mene pas a une
/// impasse : partout ailleurs, changer son mot de passe exige l'ancien.
class PasswordRecovery extends Notifier<bool> {
  @override
  bool build() {
    final subscription = ref
        .watch(authRepositoryProvider)
        .passwordRecoveries
        .listen((_) => state = true);
    ref.onDispose(subscription.cancel);
    return false;
  }

  /// Le mot de passe vient d'etre change : la retenue est levee.
  void resolved() => state = false;
}

final passwordRecoveryProvider = NotifierProvider<PasswordRecovery, bool>(
  PasswordRecovery.new,
);

// --- Profil personnel -------------------------------------------------------

final profileRepositoryProvider = Provider<ProfileRepository>((ref) {
  return ProfileRepository(ref.watch(supabaseClientProvider));
});

final operationalSettingsRepositoryProvider =
    Provider<OperationalSettingsRepository>((ref) {
      return OperationalSettingsRepository(ref.watch(supabaseClientProvider));
    });

/// La devise peut-elle encore changer ? Relu a chaque ouverture du
/// reglage : un montant saisi entre-temps la verrouille.
final currencyLockedProvider = FutureProvider.autoDispose<bool>((ref) {
  ref.watch(userContextProvider);
  return ref.watch(operationalSettingsRepositoryProvider).currencyLocked();
});

final accountDeletionRepositoryProvider = Provider<AccountDeletionRepository>((
  ref,
) {
  return AccountDeletionRepository(ref.watch(supabaseClientProvider));
});

final organizationDeletionRepositoryProvider =
    Provider<OrganizationDeletionRepository>((ref) {
      return OrganizationDeletionRepository(ref.watch(supabaseClientProvider));
    });

/// La demande de suppression de l'organisation, pour le bandeau et le
/// reglage (ADR-026). `null` hors d'une organisation : il n'y a rien a lire.
final deletionRequestProvider = FutureProvider<DeletionRequest?>((ref) async {
  final context = await ref.watch(userContextProvider.future);
  if (!context.isOrganizationMember) return null;
  return ref.watch(organizationDeletionRepositoryProvider).status();
});

/// Profil du compte connecte, recharge a chaque changement de session.
///
/// Distinct de `userContextProvider` : celui-ci porte le role et le
/// perimetre, resolus par le serveur ; celui-la porte le nom et le
/// telephone, que l'utilisateur ecrit lui-meme.
final userProfileProvider = FutureProvider<UserProfile?>((ref) async {
  final user = ref.watch(authUserProvider).value;
  if (user == null) return null;
  return ref.watch(profileRepositoryProvider).current();
});

// --- Identite et contexte ---------------------------------------------------

final userContextRepositoryProvider = Provider<UserContextRepository>((ref) {
  return SupabaseUserContextRepository(ref.watch(supabaseClientProvider));
});

/// Contexte resolu par le serveur, recharge a chaque changement de session.
///
/// Source unique de l'organisation, du role et du perimetre ferme. Le
/// client ne deduit rien : declarer `organizationId` ou `role` ici ne
/// changerait rien a ce que PostgreSQL accorde.
/// L'inscription en libre-service (ADR-023).
final signupRepositoryProvider = Provider<SignupRepository>((ref) {
  return SupabaseSignupRepository(ref.watch(supabaseClientProvider));
});

final userContextProvider = FutureProvider<UserContext>((ref) async {
  final user = ref.watch(authUserProvider).value;
  if (user == null) return const UserContext.signedOut();
  return ref.watch(userContextRepositoryProvider).resolve();
});

/// Perimetre d'acces, derive du contexte serveur.
final accessScopeProvider = FutureProvider<AccessScope>((ref) async {
  final context = await ref.watch(userContextProvider.future);
  return AccessScope.fromContext(context);
});

/// Controle d'acces cote interface.
///
/// Tant que le perimetre n'est pas charge, l'utilisateur n'a aucun droit :
/// on prefere masquer brievement une fonction que d'en afficher une a
/// laquelle il n'a pas droit.
final accessProvider = Provider<AccessControl>((ref) {
  final scope = ref.watch(accessScopeProvider).value;
  return scope == null ? const AccessControl.signedOut() : AccessControl(scope);
});

// --- Fermes ----------------------------------------------------------------

final farmsRepositoryProvider = Provider<FarmsRepository>((ref) {
  return FarmsRepository(ref.watch(supabaseClientProvider));
});

/// Fermes que l'utilisateur peut ouvrir.
///
/// La liste vient du serveur, filtree par RLS. Le client ne la deduit
/// jamais de son propre perimetre : ce serait faire du filtre client une
/// frontiere de securite.
final accessibleFarmsProvider = FutureProvider<List<Farm>>((ref) async {
  final context = await ref.watch(userContextProvider.future);
  if (!context.isOrganizationMember) return const <Farm>[];

  return ref
      .watch(farmsRepositoryProvider)
      .accessibleFarms(context.organizationId!);
});

/// Ferme sur laquelle on travaille.
///
/// EN MEMOIRE SEULEMENT. L'application ne stocke plus rien sur l'appareil
/// (ADR-008) : le choix est donc redemande a chaque lancement. Sans effet
/// pour qui n'a qu'une ferme, ce qui est le cas de la plupart des
/// gestionnaires.
///
/// Par defaut, la plus ancienne ferme active du perimetre
/// ([defaultFarmId]) : le meme compte ouvre la meme ferme a chaque
/// chargement. Tant que la liste des fermes se lit, `null` : la garde de
/// ferme courante patiente. Un choix hors perimetre n'ouvrirait rien de
/// toute facon : RLS refuserait les donnees.
class CurrentFarm extends Notifier<String?> {
  @override
  String? build() {
    final farms = ref.watch(accessScopeProvider).value?.farmIds;
    if (farms == null || farms.isEmpty) return null;

    // Un choix deja fait survit au rechargement du perimetre, tant que la
    // ferme y figure encore.
    final chosen = stateOrNull;
    if (chosen != null && farms.contains(chosen)) return chosen;

    if (farms.length == 1) return farms.single;

    // Liste illisible : l'identifiant le plus petit, stable lui aussi.
    final fallback = (farms.toList()..sort()).first;
    return switch (ref.watch(accessibleFarmsProvider)) {
      AsyncData(:final value) => defaultFarmId(value, farms) ?? fallback,
      AsyncError() => fallback,
      _ => null,
    };
  }

  void select(String farmId) => state = farmId;
}

final currentFarmIdProvider = NotifierProvider<CurrentFarm, String?>(
  CurrentFarm.new,
);

// --- Interface ---------------------------------------------------------------

/// Sidebar repliee ou deployee, sur grand ecran.
///
/// En memoire, comme le reste : un confort d'affichage ne justifie pas de
/// garder une base de donnees sur l'appareil.
class SidebarCollapsed extends Notifier<bool> {
  @override
  bool build() => false;

  void toggle() => state = !state;
}

final sidebarCollapsedProvider = NotifierProvider<SidebarCollapsed, bool>(
  SidebarCollapsed.new,
);

// --- Cheptel et production ---------------------------------------------------

final livestockRepositoryProvider = Provider<LivestockRepository>((ref) {
  return LivestockRepository(ref.watch(supabaseClientProvider));
});

final collectionsRepositoryProvider = Provider<CollectionsRepository>((ref) {
  return CollectionsRepository(ref.watch(supabaseClientProvider));
});

final productionLiveFeedProvider = Provider<ProductionLiveFeed>((ref) {
  return ProductionLiveFeed(ref.watch(supabaseClientProvider));
});

final mortalityCausesRepositoryProvider = Provider<MortalityCausesRepository>((
  ref,
) {
  return MortalityCausesRepository(ref.watch(supabaseClientProvider));
});

// --- Stocks et finances --------------------------------------------------------

final inventoryRepositoryProvider = Provider<InventoryRepository>((ref) {
  return InventoryRepository(ref.watch(supabaseClientProvider));
});

final homeLayoutRepositoryProvider = Provider<HomeLayoutRepository>((ref) {
  return HomeLayoutRepository(ref.watch(supabaseClientProvider));
});

final financeRepositoryProvider = Provider<FinanceRepository>((ref) {
  return FinanceRepository(ref.watch(supabaseClientProvider));
});

final contactsRepositoryProvider = Provider<ContactsRepository>((ref) {
  return ContactsRepository(ref.watch(supabaseClientProvider));
});

final whatsappLinkRepositoryProvider = Provider<WhatsappLinkRepository>((ref) {
  return WhatsappLinkRepository(ref.watch(supabaseClientProvider));
});

final exportsRepositoryProvider = Provider<ExportsRepository>((ref) {
  return ExportsRepository(ref.watch(supabaseClientProvider));
});

// --- Suivi par periode --------------------------------------------------------

final insightsRepositoryProvider = Provider<InsightsRepository>((ref) {
  return InsightsRepository(ref.watch(supabaseClientProvider));
});

/// Devise de travail de l'organisation.
///
/// LUE SUR LE SERVEUR, pas ecrite en dur. `current_user_context()` la
/// porte, comme le role et le perimetre : une organisation ivoirienne
/// facture en XOF, et un total mixte serait faux sans que rien ne le
/// signale.
///
/// LE REPLI SUR GNF NE VAUT QUE POUR UN CONTEXTE PAS ENCORE CHARGE. Une
/// chaine vide ferait echouer la contrainte `currency_code` de PostgreSQL
/// au moment d'enregistrer, apres que l'utilisateur a tout saisi.
final workingCurrencyProvider = Provider<String>((ref) {
  return ref.watch(userContextProvider).value?.organizationCurrency ?? 'GNF';
});
