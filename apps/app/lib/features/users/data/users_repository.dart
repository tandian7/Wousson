import 'package:flutter/foundation.dart' show setEquals;
import 'package:supabase_flutter/supabase_flutter.dart' as supabase;

import '../../../core/config/app_config.dart';
import '../../../core/errors/server_messages.dart';
import '../../../core/i18n/l10n.dart';
import '../../../core/permissions/roles.dart';
import '../domain/invitation.dart';
import '../domain/organization_member.dart';

/// Acces aux membres et aux invitations de l'organisation courante.
///
/// AUCUN filtre `organization_id` n'est pose ici, et c'est deliberé. Les
/// politiques RLS filtrent deja : ajouter un filtre client laisserait croire
/// que c'est lui qui protege, et masquerait une eventuelle faille de policy
/// au lieu de la reveler.
///
/// Voir `docs/architecture/ADR-002-multi-tenancy-rls.md`.
abstract interface class UsersRepository {
  Future<List<OrganizationMember>> members();

  Future<List<Invitation>> invitations();

  /// Invite [email] avec [role], et fait partir le courriel.
  ///
  /// [organizationId] N'EST HONORE QUE POUR L'EQUIPE PLATEFORME, et le
  /// serveur en juge seul : `create_invitation` ignore ce parametre pour
  /// tout autre appelant, au profit de sa propre organisation. Il sert a
  /// reinviter le responsable d'un client depuis la console, la
  /// plateforme n'appartenant a aucune organisation, sans lui la fonction
  /// refusait « aucune organisation active ».
  Future<IssuedInvitation> invite({
    required String email,
    required OrgRole role,
    String? farmId,
    String? organizationId,
    Set<MemberDuty>? duties,
  });

  Future<void> revokeInvitation(String invitationId);

  /// Decrit l'invitation portant ce jeton, SANS l'accepter.
  ///
  /// De quoi composer le formulaire de premiere inscription : l'adresse
  /// invitee, ce qu'on lui propose de rejoindre, et si son compte porte
  /// deja un nom. Leve [InvitationNotAccepted] avec les memes raisons que
  /// l'acceptation.
  Future<InvitationPreview> previewInvitation(String token);

  /// Accepte l'invitation portant ce jeton, et rattache l'appelant.
  ///
  /// TOUT SE DECIDE COTE SERVEUR. `accept_invitation` verifie le jeton,
  /// l'etat de l'invitation et l'adresse du compte connecte, puis ecrit
  /// l'appartenance et le rattachement a la ferme. Modifier le jeton ou
  /// l'adresse dans le navigateur ne change donc ni l'organisation, ni la
  /// ferme, ni le role obtenus.
  ///
  /// Leve [InvitationNotAccepted], jamais l'exception brute de la base.
  Future<AcceptedInvitation> acceptInvitation(String token);

  /// Retire un membre de l'organisation.
  ///
  /// SON PROFIL RESTE, donc ses saisies gardent son nom. Le serveur refuse
  /// qu'un responsable se retire lui-meme ou retire le dernier responsable
  /// actif.
  Future<void> removeMember(String userId);

  /// Supprime les invitations revoquees ou expirees. Retourne le nombre
  /// d'invitations effacees. Les acceptees restent : elles disent comment
  /// un membre est entre.
  Future<int> purgeClosedInvitations();

  /// Change le role d'un membre.
  ///
  /// DEUX GARDE-FOUS COTE SERVEUR, et aucun des deux n'est negociable :
  /// `app.guard_member_self_demotion` empeche de reduire son propre acces,
  /// et `app.guard_last_active_manager` empeche de retirer le dernier
  /// responsable actif. Une organisation sans responsable serait
  /// definitivement bloquee, personne ne pourrait plus inviter.
  Future<void> changeRole({required String userId, required OrgRole role});

  /// Attribue les blocs de gestes d'un membre, soi compris (ADR-027).
  /// `set_member_duties` refuse tout appelant qui n'est pas responsable de
  /// l'organisation de ce membre.
  Future<void> setDuties({
    required String userId,
    required Set<MemberDuty> duties,
  });

  /// Desactive ou reactive un membre.
  ///
  /// ON NE SUPPRIME PAS UN MEMBRE. Ses saisies portent son identite : le
  /// retirer laisserait des collectes et des depenses sans auteur. On le
  /// desactive, il perd tout acces, et l'historique reste lisible.
  Future<void> changeStatus({
    required String userId,
    required MemberStatus status,
  });

  /// Fermes auxquelles chaque membre est rattache, indexees par
  /// utilisateur.
  Future<Map<String, Set<String>>> farmAssignments();

  /// Rattache un membre a une ferme.
  Future<void> attachToFarm({
    required String organizationId,
    required String farmId,
    required String userId,
  });

  /// Retire un membre d'une ferme.
  Future<void> detachFromFarm({required String farmId, required String userId});
}

class SupabaseUsersRepository implements UsersRepository {
  const SupabaseUsersRepository(this._client);

  final supabase.SupabaseClient _client;

  /// Nom de l'Edge Function qui cree l'invitation puis tente l'envoi.
  static const String _inviteFunction = 'invite-user';

  @override
  Future<List<OrganizationMember>> members() async {
    final rows = await _client
        .from('organization_members')
        .select('user_id, role, status, duties, created_at')
        .order('created_at');

    final profiles = await _profilesById(
      rows.map((row) => row['user_id'] as String),
    );

    return rows
        .map(
          (row) => OrganizationMember.fromRow(<String, Object?>{
            ...row,
            'profiles': profiles[row['user_id']],
          }),
        )
        .toList();
  }

  /// Profils de ces utilisateurs, indexes par identifiant.
  ///
  /// DEUX REQUETES PLUTOT QU'UNE JOINTURE POSTGREST, et c'est un choix.
  ///
  /// La version imbriquee, `select('..., profiles(full_name, email)')`,
  /// ne chargeait rien : PostgREST ne devine pas un rapprochement, il le lit
  /// dans les cles etrangeres, et `organization_members.user_id` reference
  /// `auth.users`, pas `public.profiles`. La requete echouait sur
  /// « Could not find a relationship between 'organization_members' and
  /// 'profiles' », et l'ecran Utilisateurs restait vide pour tout le monde.
  ///
  /// On pourrait rebrancher la cle etrangere sur `profiles`, c'est meme la
  /// relation la plus juste. Mais l'ecran dependrait alors de la TOPOLOGIE
  /// des cles pour afficher un nom, ce qui est exactement la fragilite qui
  /// vient de le casser : une contrainte deplacee, et l'ecran retombe.
  ///
  /// Deux lectures explicites tiennent quel que soit le schema. Une equipe
  /// de ferme compte quelques personnes : le second aller-retour ne se voit
  /// pas.
  ///
  /// L'ISOLATION RESTE CELLE DE POSTGRESQL. `profiles_select` n'ouvre que
  /// son propre profil et ceux de son organisation ; demander des
  /// identifiants voisins ne renverrait rien.
  Future<Map<String, Map<String, Object?>>> _profilesById(
    Iterable<String> userIds,
  ) async {
    final ids = userIds.toSet().toList(growable: false);
    if (ids.isEmpty) return const <String, Map<String, Object?>>{};

    final rows = await _client
        .from('profiles')
        .select('id, full_name, email')
        .inFilter('id', ids);

    return <String, Map<String, Object?>>{
      for (final row in rows) row['id'] as String: row,
    };
  }

  @override
  Future<List<Invitation>> invitations() async {
    final rows = await _client
        .from('invitations')
        .select(
          'id, email, role, status, created_at, expires_at, farm_id, '
          'created_by',
        )
        .order('created_at', ascending: false);

    // Meme raison que pour les membres : le nom de l'invitant se lit en
    // deux temps, jamais par une imbrication qui suppose une cle etrangere
    // vers `profiles`.
    final profiles = await _profilesById(
      rows.map((row) => row['created_by'] as String?).whereType<String>(),
    );

    return rows
        .map(
          (row) => Invitation.fromRow(<String, Object?>{
            ...row,
            'invited_by': profiles[row['created_by']],
          }),
        )
        .toList();
  }

  @override
  Future<IssuedInvitation> invite({
    required String email,
    required OrgRole role,
    String? farmId,
    String? organizationId,
    Set<MemberDuty>? duties,
  }) async {
    // DEUX CHEMINS, ET LE SECOND N'EST PAS UN PIS-ALLER.
    //
    // L'Edge Function cree l'invitation avec le JWT de l'appelant, puis
    // tente l'envoi du courriel avec la cle serveur. L'autorisation reste
    // celle de l'utilisateur, jamais celle de la fonction.
    //
    // Elle est deployee. Mais un deploiement n'est pas une garantie : une
    // fonction se supprime, un projet se recree, et le repli couvre aussi
    // le reseau coupe. Sans lui, inviter quelqu'un echouerait purement et
    // simplement, le responsable ne pourrait constituer aucune equipe,
    // alors que PostgreSQL, lui, est pret a enregistrer l'invitation.
    //
    // Le repli appelle donc `create_invitation` directement. C'est la MEME
    // fonction que celle employee par l'Edge Function, avec les memes
    // controles cote serveur, elle est `security definer` et deduit
    // l'organisation de l'appelant. Rien n'est contourne : seul l'ENVOI du
    // courriel manque, et c'est dit.
    //
    // LA SESSION PART AVEC L'APPEL, sans qu'on ait a la poser.
    // `supabase_flutter` tient l'en-tete `Authorization` du client de
    // fonctions a jour a chaque changement de session. On verifie tout de
    // meme qu'il y en a une : un 401 apres un aller-retour reseau est un
    // moins bon message qu'un refus immediat.
    if (_client.auth.currentSession == null) {
      throw InvitationFailure(
        InvitationError.unauthenticated,
        currentL10n.usrRepoSessionExpired,
      );
    }

    // LE REPLI NE COUVRE QUE L'ABSENCE DE REPONSE, et cette limite est
    // tout l'objet de la structure ci-dessous. Il englobait auparavant la
    // LECTURE de la reponse : une invitation partie normalement, dont le
    // client trebuchait a la relire, etait donc recreee, et l'ecran
    // annoncait un envoi manque alors que le courriel etait parti.
    final supabase.FunctionResponse reponse;
    try {
      reponse = await _client.functions.invoke(
        _inviteFunction,
        body: <String, Object?>{
          'email': email,
          'role': role.wireName,
          'farm_id': ?farmId,
          'organization_id': ?organizationId,
          'duties': ?_wire(duties),
        },
      );
    } on supabase.FunctionException catch (error) {
      // RIEN N'A ETE CREE : on enregistre l'invitation nous-memes, la creer
      // est le geste utile et l'envoyer un confort.
      if (nothingWasCreated(error.status)) {
        return _inviteWithoutEmail(
          email: email,
          role: role,
          farmId: farmId,
          organizationId: organizationId,
          duties: duties,
        );
      }

      // LA FONCTION A TOURNE, ET ELLE A REFUSE. Adresse deja membre, role
      // interdit, ferme manquante : rejouer `create_invitation` se ferait
      // refuser pareillement, en remplacant un message ecrit pour
      // l'utilisateur par une erreur de base brute.
      final details = error.details;
      final corps = details is Map ? details : const <String, Object?>{};
      throw InvitationFailure(
        InvitationError.fromCode(corps['code'] as String?) ??
            InvitationError.serverError,
        corps['error'] == null
            ? currentL10n.usrRepoInviteFailed
            : translateServerMessage(corps['error'].toString(), currentL10n),
      );
    } on Object {
      // Aucune reponse exploitable, et pas meme un statut a lire.
      return _inviteWithoutEmail(
        email: email,
        role: role,
        farmId: farmId,
        organizationId: organizationId,
        duties: duties,
      );
    }

    // A PARTIR D'ICI LA FONCTION A REPONDU 2xx. On ne rejoue plus rien :
    // l'invitation existe cote serveur, la recreer ferait un doublon.
    final data = reponse.data;
    final payload = data is Map
        ? Map<String, Object?>.from(data)
        : const <String, Object?>{};

    final invitationId = payload['invitation_id'] as String?;
    if (invitationId == null) {
      throw InvitationFailure(
        InvitationError.serverError,
        currentL10n.usrRepoUnreadable,
      );
    }

    // LES BLOCS ENREGISTRES DOIVENT ETRE CEUX DEMANDES. Une fonction
    // `invite-user` anterieure a l'ADR-027 ignore les blocs et n'en renvoie
    // aucun : l'invitation porterait alors ceux du role par defaut, soit
    // plus de droits que le responsable n'en a choisi. On la revoque plutot
    // que de laisser partir un acces qu'il n'a pas voulu.
    if (duties != null) {
      final recorded = MemberDuty.parseAll(payload['duties']);
      if (payload['duties'] == null || !setEquals(recorded, duties)) {
        await revokeInvitation(invitationId);
        throw InvitationFailure(
          InvitationError.serverError,
          currentL10n.usrRepoDutiesNotRecorded,
        );
      }
    }

    // `token` et `accept_url` SONT ABSENTS QUAND LE COURRIEL EST PARTI.
    // Le serveur ne les renvoie qu'en cas d'echec d'envoi (audit API-2).
    final token = payload['token'] as String?;

    return IssuedInvitation(
      invitationId: invitationId,
      email: payload['email'] as String? ?? email,
      token: token,
      expiresAt:
          DateTime.tryParse(payload['expires_at'] as String? ?? '') ??
          DateTime.now().toUtc().add(const Duration(days: 7)),
      deliveredByEmail: payload['delivered_by_email'] == true,
      acceptUrl:
          payload['accept_url'] as String? ??
          (token == null ? null : AppConfig.acceptInvitationUrl(token)),
      deliveryProblem: InvitationError.fromCode(
        payload['delivery_code'] as String?,
      ),
      deliveryNote: payload['delivery_note'] as String?,
    );
  }

  /// Cree l'invitation sans passer par l'Edge Function.
  ///
  /// Le lien se transmet alors a la main, la feuille propose de le copier.
  /// En Guinee, c'est souvent ainsi que ca se passe de toute facon : le
  /// jeton part par messagerie instantanee, pas par courriel.
  Future<IssuedInvitation> _inviteWithoutEmail({
    required String email,
    required OrgRole role,
    String? farmId,
    String? organizationId,
    Set<MemberDuty>? duties,
  }) async {
    final payload = await _client.rpc<Map<String, dynamic>>(
      'create_invitation',
      params: <String, Object?>{
        'p_email': email,
        'p_role': role.wireName,
        'p_farm_id': farmId,
        'p_organization_id': organizationId,
        'p_duties': _wire(duties),
        // Meme duree qu'a l'ouverture du client quand c'est la plateforme
        // qui pose l'invitation. Voir `invite-user`.
        'p_valid_for': organizationId == null ? '7 days' : '14 days',
      },
    );

    final token = payload['token']! as String;

    return IssuedInvitation(
      invitationId: payload['invitation_id']! as String,
      email: payload['email']! as String,
      token: token,
      expiresAt:
          DateTime.tryParse(payload['expires_at'] as String? ?? '') ??
          DateTime.now().toUtc().add(const Duration(days: 7)),
      // JAMAIS `true` ici : rien n'a ete envoye, et le dire faux ferait
      // attendre un courriel qui n'arrivera pas.
      deliveredByEmail: false,
      // UN LIEN, PAS UN JETON. L'ecran propose de « copier le lien » : sans
      // cette ligne il copiait une suite hexadecimale, dont le destinataire
      // ne pouvait rien faire.
      acceptUrl: AppConfig.acceptInvitationUrl(token),
      deliveryProblem: InvitationError.emailNotSent,
    );
  }

  @override
  Future<void> removeMember(String userId) async {
    // RETIRER N'EST PAS DESACTIVER. Desactiver garde le membre dans la
    // liste et se defait ; retirer le fait sortir de l'organisation. Les
    // deux refus qui comptent, soi-meme, dernier responsable actif,
    // sont tenus par la fonction, pas par cet ecran.
    await _client.rpc<Map<String, Object?>>(
      'remove_member',
      params: <String, Object?>{'p_user_id': userId},
    );
  }

  @override
  Future<int> purgeClosedInvitations() async {
    final removed = await _client.rpc<Object?>('purge_closed_invitations');
    return (removed as num?)?.toInt() ?? 0;
  }

  @override
  Future<InvitationPreview> previewInvitation(String token) async {
    try {
      final payload = await _client.rpc<Map<String, dynamic>>(
        'invitation_preview',
        params: <String, Object?>{'p_token': token},
      );
      return InvitationPreview.fromRow(Map<String, Object?>.from(payload));
    } on supabase.PostgrestException catch (error) {
      throw InvitationNotAccepted(_refusalFor(error.code));
    } on Object {
      throw const InvitationNotAccepted(InvitationRefusal.unavailable);
    }
  }

  /// Les codes viennent de `invitation_preview` et `accept_invitation`,
  /// qui les documentent et les tiennent identiques.
  ///
  /// Une exception inconnue ne se traduit pas en refus metier : elle dit
  /// « indisponible », ce qui invite a reessayer plutot qu'a redemander
  /// une invitation qui est peut-etre encore bonne.
  static InvitationRefusal _refusalFor(String? code) => switch (code) {
    '42501' => InvitationRefusal.unknownOrOtherAccount,
    '22023' => InvitationRefusal.expired,
    '55000' => InvitationRefusal.alreadyUsed,
    '23505' => InvitationRefusal.otherOrganization,
    _ => InvitationRefusal.unavailable,
  };

  @override
  Future<AcceptedInvitation> acceptInvitation(String token) async {
    try {
      final payload = await _client.rpc<Map<String, dynamic>>(
        'accept_invitation',
        params: <String, Object?>{'p_token': token},
      );
      return AcceptedInvitation.fromRow(Map<String, Object?>.from(payload));
    } on supabase.PostgrestException catch (error) {
      throw InvitationNotAccepted(_refusalFor(error.code));
    } on Object {
      throw const InvitationNotAccepted(InvitationRefusal.unavailable);
    }
  }

  @override
  Future<void> revokeInvitation(String invitationId) async {
    // Revocation par simple mise a jour : la policy `invitations_update`
    // n'autorise que `revoked` et `expired`. Passer a `accepted` echouerait,
    // ce qui est le comportement voulu.
    await _client
        .from('invitations')
        .update(<String, Object?>{'status': 'revoked'})
        .eq('id', invitationId);
  }

  @override
  Future<void> changeRole({
    required String userId,
    required OrgRole role,
  }) async {
    await _client
        .from('organization_members')
        .update(<String, Object?>{'role': role.wireName})
        .eq('user_id', userId);
  }

  @override
  Future<void> setDuties({
    required String userId,
    required Set<MemberDuty> duties,
  }) async {
    await _client.rpc<Object?>(
      'set_member_duties',
      params: <String, Object?>{'p_user_id': userId, 'p_duties': _wire(duties)},
    );
  }

  /// Les blocs tels que PostgreSQL les nomme. `null` reste `null` : le
  /// serveur applique alors ceux du role par defaut.
  static List<String>? _wire(Set<MemberDuty>? duties) => duties == null
      ? null
      : <String>[for (final duty in duties) duty.wireName];

  @override
  Future<void> changeStatus({
    required String userId,
    required MemberStatus status,
  }) async {
    await _client
        .from('organization_members')
        .update(<String, Object?>{'status': status.wireName})
        .eq('user_id', userId);
  }

  @override
  Future<Map<String, Set<String>>> farmAssignments() async {
    final rows = await _client.from('farm_members').select('user_id, farm_id');

    final byUser = <String, Set<String>>{};
    for (final row in rows) {
      final userId = row['user_id'] as String;
      (byUser[userId] ??= <String>{}).add(row['farm_id'] as String);
    }
    return byUser;
  }

  @override
  Future<void> attachToFarm({
    required String organizationId,
    required String farmId,
    required String userId,
  }) async {
    await _client.from('farm_members').insert(<String, Object?>{
      'organization_id': organizationId,
      'farm_id': farmId,
      'user_id': userId,
    });
  }

  @override
  Future<void> detachFromFarm({
    required String farmId,
    required String userId,
  }) async {
    await _client
        .from('farm_members')
        .delete()
        .eq('farm_id', farmId)
        .eq('user_id', userId);
  }
}
