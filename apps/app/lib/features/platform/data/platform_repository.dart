import 'package:supabase_flutter/supabase_flutter.dart' as supabase;

import '../../../core/config/app_config.dart';
import '../../../core/permissions/roles.dart';
import '../../users/domain/invitation.dart';
import '../domain/platform_organization.dart';

/// Acces a la console plateforme.
///
/// Toutes les operations passent par des fonctions PostgreSQL qui
/// revalident l'appartenance a l'equipe. Un client qui appellerait ces
/// memes fonctions recevrait `42501`, meme si l'interface les lui avait
/// laissees visibles.
abstract interface class PlatformRepository {
  Future<List<PlatformOrganization>> organizations();

  /// Ouvre un client : organisation, premiere ferme, invitation du
  /// responsable. Les trois ensemble ou rien.
  Future<ProvisionedOrganization> provisionOrganization({
    required String name,
    required String managerEmail,
    String? farmName,
  });

  /// Supprime definitivement une ferme et tout ce qu'elle porte.
  ///
  /// SANS RETOUR. A distinguer de `setFarmActive`, qui ferme une ferme en
  /// gardant son histoire. Ici, collectes, ventes, depenses et mouvements
  /// disparaissent. Le nom doit etre confirme, et le serveur le verifie.
  Future<void> deleteFarm({
    required String farmId,
    required String confirmName,
  });

  /// Supprime definitivement une organisation, ses fermes et leur contenu.
  ///
  /// Les comptes des membres survivent : seule leur appartenance part.
  Future<void> deleteOrganization({
    required String organizationId,
    required String confirmName,
  });

  Future<void> createFarm({
    required String organizationId,
    required String name,
  });

  /// Invite un membre dans une organisation designee.
  Future<String> inviteToOrganization({
    required String organizationId,
    required String email,
    required OrgRole role,
  });

  /// Abonnements des organisations clientes, plan compris.
  Future<List<SubscriptionLine>> subscriptions();

  /// Dernieres ecritures tracees, de la plus recente a la plus ancienne.
  Future<List<AuditEntry>> auditTrail({int limit = 100});

  /// Renomme une organisation.
  ///
  /// `organizations_update` n'est ouverte qu'a l'equipe plateforme : un
  /// responsable client lit son organisation, il ne la renomme pas. Le nom
  /// figure sur des documents et dans la facturation.
  Future<void> renameOrganization({
    required String organizationId,
    required String name,
  });

  /// Enregistre l'identite legale d'un client.
  ///
  /// CE SONT LES MENTIONS DES PIECES QU'IL EMET : raison sociale, forme
  /// juridique, NIF, RCCM, regime fiscal, adresse, telephone, courriel.
  /// Elles restent a l'equipe Wousson parce qu'elles engagent chaque
  /// facture deja imprimee -- un NIF corrige apres coup rendrait faux tout
  /// ce qui est sorti avant.
  ///
  /// Un champ absent de [changes] n'est pas touche ; une chaine vide efface
  /// la mention. La distinction compte : effacer un NIF errone est un geste
  /// legitime, le faire par inadvertance ne l'est pas.
  Future<void> updateLegalIdentity({
    required String organizationId,
    required Map<String, String?> changes,
  });

  /// Renomme une ferme, ou change son emplacement.
  Future<void> updateFarm({
    required String farmId,
    String? name,
    String? location,
  });

  /// Ferme ou rouvre une ferme.
  ///
  /// DESACTIVER, JAMAIS SUPPRIMER. Une ferme porte des collectes, des
  /// mortalites, des ventes -- tout un historique qui doit rester lisible.
  /// La supprimer emporterait des annees de saisies, et il n'existe
  /// d'ailleurs aucune policy de suppression sur `farms` : le refus est
  /// dans le schema, pas seulement dans l'interface.
  Future<void> setFarmActive({required String farmId, required bool active});

  /// Change le statut d'un membre : actif, suspendu, desactive.
  ///
  /// Sert a retirer le responsable d'une organisation sans effacer ses
  /// saisies : « collecte creee par Mamadou » reste lisible.
  Future<void> setMemberStatus({
    required String userId,
    required String organizationId,
    required String status,
  });
}

class SupabasePlatformRepository implements PlatformRepository {
  /// L'Edge Function qui cree ET envoie. La meme que pour une invitation
  /// ordinaire : un seul endroit ou le courriel part.
  static const String _inviteFunction = 'invite-user';

  const SupabasePlatformRepository(this._client);

  final supabase.SupabaseClient _client;

  @override
  Future<List<PlatformOrganization>> organizations() async {
    final response = await _client.rpc<List<Object?>?>(
      'platform_organizations',
    );
    if (response == null) return const <PlatformOrganization>[];

    return response
        .map(
          (entry) =>
              PlatformOrganization.fromJson(entry! as Map<String, Object?>),
        )
        .toList();
  }

  @override
  Future<ProvisionedOrganization> provisionOrganization({
    required String name,
    required String managerEmail,
    String? farmName,
  }) async {
    // L'EDGE FUNCTION D'ABORD, parce qu'elle envoie le courriel. Le
    // responsable doit recevoir son lien, pas se le faire transmettre a la
    // main. L'autorisation reste celle de l'appelant : la fonction appelle
    // `provision_organization` avec son JWT, et seule l'equipe plateforme
    // y a droit.
    // LE REPLI NE COUVRE QUE L'ABSENCE DE REPONSE. Il englobait la LECTURE
    // de la reponse, et c'est ce qui a ouvert DEUX organisations « Lamine
    // CISSE » le 4 septembre 2026 : la fonction avait cree l'organisation
    // et envoye le courriel, le client trebuchait en relisant sa reponse,
    // et le repli recreait tout -- en annoncant un envoi manque.
    //
    // Une organisation n'a pas de contrainte d'unicite qui rattraperait le
    // doublon. La lecture ne doit donc jamais retomber sur la creation.
    final supabase.FunctionResponse reponse;
    try {
      reponse = await _client.functions.invoke(
        _inviteFunction,
        body: <String, Object?>{
          'mode': 'provision',
          'name': name,
          'manager_email': managerEmail,
          'farm_name': ?farmName,
        },
      );
    } on supabase.FunctionException catch (error) {
      // Rien n'a ete cree : on ouvre le client nous-memes.
      if (nothingWasCreated(error.status)) {
        return _provisionWithoutEmail(
          name: name,
          managerEmail: managerEmail,
          farmName: farmName,
        );
      }

      // La fonction a tourne, et elle a refuse. Rejouer la creation la
      // ferait refuser pareillement, en perdant le message.
      final details = error.details;
      final corps = details is Map ? details : const <String, Object?>{};
      throw InvitationFailure(
        InvitationError.fromCode(corps['code'] as String?) ??
            InvitationError.serverError,
        corps['error']?.toString() ??
            'Le client n a pas pu etre ouvert. Reessayez.',
      );
    } on Object {
      // Aucune reponse exploitable, et pas meme un statut a lire.
      return _provisionWithoutEmail(
        name: name,
        managerEmail: managerEmail,
        farmName: farmName,
      );
    }

    final data = reponse.data;
    final payload = data is Map
        ? Map<String, Object?>.from(data)
        : const <String, Object?>{};

    final organizationId = payload['organization_id'] as String?;
    if (organizationId == null) {
      throw const InvitationFailure(
        InvitationError.serverError,
        'Le client a peut-etre ete ouvert, mais la reponse du serveur est '
        'illisible. Verifiez la liste des clients avant de recommencer.',
      );
    }

    // `token` et `accept_url` SONT ABSENTS QUAND LE COURRIEL EST PARTI.
    final token = payload['token'] as String?;

    return ProvisionedOrganization(
      organizationId: organizationId,
      organizationName: payload['organization_name'] as String? ?? name,
      managerEmail: payload['email'] as String? ?? managerEmail,
      invitationToken: token,
      farmId: payload['farm_id'] as String?,
      acceptUrl:
          payload['accept_url'] as String? ??
          (token == null ? null : AppConfig.acceptInvitationUrl(token)),
      deliveredByEmail: payload['delivered_by_email'] == true,
      deliveryProblem: InvitationError.fromCode(
        payload['delivery_code'] as String?,
      ),
      deliveryNote: payload['delivery_note'] as String?,
    );
  }

  /// Ouvre le client sans passer par l'Edge Function.
  ///
  /// Aucun courriel ne part : l'ecran le dit et propose le lien.
  Future<ProvisionedOrganization> _provisionWithoutEmail({
    required String name,
    required String managerEmail,
    String? farmName,
  }) async {
    final response = await _client.rpc<Map<String, Object?>>(
      'provision_organization',
      params: <String, Object?>{
        'p_name': name,
        'p_manager_email': managerEmail,
        'p_farm_name': farmName,
      },
    );

    final invitation = response['invitation']! as Map<String, Object?>;
    final token = invitation['token']! as String;

    return ProvisionedOrganization(
      organizationId: response['organization_id']! as String,
      organizationName: response['organization_name']! as String,
      managerEmail: invitation['email']! as String,
      invitationToken: token,
      farmId: response['farm_id'] as String?,
      // JAMAIS `true` ici : rien n'a ete envoye, et le dire faux ferait
      // attendre un courriel qui n'arrivera pas.
      deliveredByEmail: false,
      // UN LIEN, PAS UN JETON : l'ecran propose de le copier.
      acceptUrl: AppConfig.acceptInvitationUrl(token),
      deliveryProblem: InvitationError.emailNotSent,
    );
  }

  @override
  Future<void> deleteFarm({
    required String farmId,
    required String confirmName,
  }) async {
    // Le controle d'appartenance a l'equipe plateforme est fait par la
    // fonction, en `security definer`. Un client qui appellerait ce meme
    // RPC recevrait 42501, meme si l'interface le lui avait laisse.
    await _client.rpc<Map<String, Object?>>(
      'delete_farm',
      params: <String, Object?>{
        'p_farm_id': farmId,
        'p_confirm_name': confirmName,
      },
    );
  }

  @override
  Future<void> deleteOrganization({
    required String organizationId,
    required String confirmName,
  }) async {
    await _client.rpc<Map<String, Object?>>(
      'delete_organization',
      params: <String, Object?>{
        'p_organization_id': organizationId,
        'p_confirm_name': confirmName,
      },
    );
  }

  @override
  Future<void> createFarm({
    required String organizationId,
    required String name,
  }) async {
    // Insertion directe : la policy `farms_insert` autorise l'equipe
    // plateforme depuis la migration `platform_console`. Pas besoin d'une
    // fonction `security definer` la ou une policy suffit.
    await _client.from('farms').insert(<String, Object?>{
      'organization_id': organizationId,
      'name': name,
    });
  }

  @override
  Future<List<SubscriptionLine>> subscriptions() async {
    final rows = await _client
        .from('subscriptions')
        .select(
          'organization_id, status, current_period_end, trial_ends_at, '
          'plans(name, price_amount, currency), organizations(name)',
        )
        .order('created_at', ascending: false);

    return rows.map(SubscriptionLine.fromRow).toList(growable: false);
  }

  @override
  Future<List<AuditEntry>> auditTrail({int limit = 100}) async {
    final rows = await _client
        .from('audit_log')
        .select(
          'action, entity_type, occurred_at, actor_role, is_platform_actor',
        )
        .order('occurred_at', ascending: false)
        .limit(limit);

    return rows.map(AuditEntry.fromRow).toList(growable: false);
  }

  @override
  Future<void> renameOrganization({
    required String organizationId,
    required String name,
  }) async {
    await _client
        .from('organizations')
        .update(<String, Object?>{'name': name})
        .eq('id', organizationId);
  }

  @override
  Future<void> updateLegalIdentity({
    required String organizationId,
    required Map<String, String?> changes,
  }) async {
    if (changes.isEmpty) return;

    await _client
        .from('organizations')
        .update(<String, Object?>{
          for (final entry in changes.entries)
            // `null` et non la chaine vide : la contrainte de colonne
            // refuse une mention faite d'espaces, et une case laissee vide
            // veut dire « pas de mention », pas « mention vide ».
            entry.key: (entry.value?.trim().isEmpty ?? true)
                ? null
                : entry.value!.trim(),
        })
        .eq('id', organizationId);
  }

  @override
  Future<void> updateFarm({
    required String farmId,
    String? name,
    String? location,
  }) async {
    final changes = <String, Object?>{'name': ?name, 'location': ?location};
    if (changes.isEmpty) return;

    await _client.from('farms').update(changes).eq('id', farmId);
  }

  @override
  Future<void> setFarmActive({
    required String farmId,
    required bool active,
  }) async {
    await _client
        .from('farms')
        .update(<String, Object?>{'is_active': active})
        .eq('id', farmId);
  }

  @override
  Future<void> setMemberStatus({
    required String userId,
    required String organizationId,
    required String status,
  }) async {
    await _client
        .from('organization_members')
        .update(<String, Object?>{'status': status})
        .eq('user_id', userId)
        .eq('organization_id', organizationId);
  }

  @override
  Future<String> inviteToOrganization({
    required String organizationId,
    required String email,
    required OrgRole role,
  }) async {
    final response = await _client.rpc<Map<String, Object?>>(
      'create_invitation',
      params: <String, Object?>{
        'p_email': email,
        'p_role': role.wireName,
        'p_organization_id': organizationId,
      },
    );
    return response['token']! as String;
  }
}

/// Un abonnement et le plan qu'il porte.
///
/// LE STATUT VIENT DU SERVEUR, JAMAIS DU CLIENT. `CLAUDE.md` interdit de
/// traiter le frontend comme source de verite d'un abonnement : ce qui est
/// lu ici sert a AFFICHER, jamais a decider qu'une fonctionnalite s'ouvre.
class SubscriptionLine {
  const SubscriptionLine({
    required this.organizationId,
    required this.status,
    this.organizationName,
    this.planName,
    this.priceAmount,
    this.currency,
    this.periodEnd,
    this.trialEndsAt,
  });

  factory SubscriptionLine.fromRow(Map<String, dynamic> row) {
    final plan = row['plans'];
    final organization = row['organizations'];
    final planFields = plan is Map<String, dynamic> ? plan : null;
    final orgFields = organization is Map<String, dynamic>
        ? organization
        : null;

    return SubscriptionLine(
      organizationId: row['organization_id'] as String,
      status: row['status'] as String? ?? 'inconnu',
      organizationName: orgFields?['name'] as String?,
      planName: planFields?['name'] as String?,
      priceAmount: (planFields?['price_amount'] as num?)?.toDouble(),
      currency: planFields?['currency'] as String?,
      periodEnd: DateTime.tryParse(row['current_period_end'] as String? ?? ''),
      trialEndsAt: DateTime.tryParse(row['trial_ends_at'] as String? ?? ''),
    );
  }

  final String organizationId;
  final String status;
  final String? organizationName;
  final String? planName;
  final double? priceAmount;
  final String? currency;
  final DateTime? periodEnd;
  final DateTime? trialEndsAt;
}

/// Une ecriture tracee.
class AuditEntry {
  const AuditEntry({
    required this.action,
    required this.entityType,
    required this.occurredAt,
    this.actorRole,
    this.isPlatformActor = false,
  });

  factory AuditEntry.fromRow(Map<String, dynamic> row) => AuditEntry(
    action: row['action'] as String? ?? '?',
    entityType: row['entity_type'] as String? ?? '?',
    occurredAt:
        DateTime.tryParse(row['occurred_at'] as String? ?? '') ??
        DateTime.fromMillisecondsSinceEpoch(0),
    actorRole: row['actor_role'] as String?,
    isPlatformActor: row['is_platform_actor'] == true,
  );

  final String action;
  final String entityType;
  final DateTime occurredAt;
  final String? actorRole;

  /// L'auteur etait-il l'equipe Wousson plutot que le client ?
  ///
  /// C'est la colonne qui compte pour l'ADR-004 : une intervention de
  /// support doit se distinguer d'une saisie de ferme.
  final bool isPlatformActor;
}
