// Utilisateurs et invitations : resolution du contexte et cycle de vie
// des invitations.
//
// Le contexte est ce qui remplace le perimetre injecte cote client. Ces
// tests verifient qu'il correspond exactement a ce que RLS accorde : une
// divergence signifierait que l'interface montre autre chose que ce que le
// serveur autorise.

import {
  asAnon,
  asUser,
  check,
  expectDenied,
  expectEqual,
  group,
} from './harness.mjs';
import { ids } from './fixtures.mjs';

const DENIED = '42501';

/// Joue une requete et rend son SQLSTATE, ou `null` si elle passe.
///
/// Comme `expectDenied`, mais sans presumer du code : ici on attend une
/// violation de contrainte (`23514`), pas un refus de RLS.
async function probe(client, sql, params = []) {
  await client.query('savepoint scope_probe');
  try {
    await client.query(sql, params);
    await client.query('rollback to savepoint scope_probe');
    await client.query('release savepoint scope_probe');
    return null;
  } catch (error) {
    await client.query('rollback to savepoint scope_probe');
    await client.query('release savepoint scope_probe');
    return error.code;
  }
}

async function contextOf(client) {
  const result = await client.query('select public.current_user_context() as c');
  return result.rows[0].c;
}

/** Appelle une fonction et retourne son resultat, ou son SQLSTATE. */
async function callOrCode(client, sql, params = []) {
  await client.query('savepoint call');
  try {
    const result = await client.query(sql, params);
    await client.query('release savepoint call');
    return { ok: true, value: result.rows[0] };
  } catch (error) {
    await client.query('rollback to savepoint call');
    await client.query('release savepoint call');
    return { ok: false, code: error.code, message: error.message };
  }
}

export async function run(client) {
  // ===================================================================
  group('Les profils d une organisation se lisent en une requete');
  // ===================================================================
  //
  // CE GROUPE EXISTE PARCE QUE L ECRAN NE CHARGEAIT RIEN.
  //
  // L'application demandait a PostgREST d'imbriquer le profil dans la ligne
  // de membre. PostgREST ne devine pas un rapprochement : il le lit dans les
  // cles etrangeres, et `organization_members.user_id` reference
  // `auth.users`, pas `public.profiles`. Aucun chemin n'existait, la requete
  // echouait, et rien ne s'affichait, sans qu'aucune donnee soit en cause.
  //
  // L'ecran lit desormais les profils separement. Ce qui suit verifie que
  // cette seconde lecture rend bien ce qu'il faut, et RIEN DE PLUS : c'est
  // `profiles_select` qui borne, pas la requete.

  await asUser(client, ids.aManager, async () => {
    const members = await client.query(
      'select user_id from public.organization_members',
    );
    const ids_ = members.rows.map((r) => r.user_id);

    const profiles = await client.query(
      'select id, full_name, email from public.profiles where id = any($1)',
      [ids_],
    );

    check(
      'chaque membre lu a un profil lisible',
      profiles.rows.length === ids_.length,
      `${profiles.rows.length} profils pour ${ids_.length} membres`,
    );

    // La borne est celle de la policy : demander l'identifiant d'un membre
    // d'une autre organisation ne rend rien.
    const voisin = await client.query(
      'select id from public.profiles where id = $1',
      [ids.bManager],
    );
    expectEqual(
      'le profil d un membre voisin reste invisible',
      voisin.rows.length,
      0,
    );
  });

  // ===================================================================
  group('Le role decide du rattachement');
  // ===================================================================
  //
  // Un gestionnaire travaille DANS une ferme : son perimetre
  // EST une ferme, et `app.current_user_farm_ids()` le lit dans
  // `farm_members`. Sans rattachement, cette liste est vide, RLS ne leur
  // accorde aucune ligne, et ils ouvrent un produit entierement vide sans
  // comprendre pourquoi, un silence, pas un refus lisible.
  //
  // Le responsable, lui, arbitre ENTRE ses fermes. Le rattacher a une seule
  // le DIMINUERAIT : il perdrait la lecture des autres.
  //
  // L'interface demande deja la ferme a l'invitation. Elle ne peut pas le
  // garantir, un appel direct passerait a cote. C'est le trigger
  // `invitations_scope_guard` qui tient la regle.

  await asUser(client, ids.aManager, async () => {
    const sansFerme = await probe(
      client,
      `select public.create_invitation('sans.ferme@test.invalid',
                                       'farm_operator')`,
    );
    expectEqual(
      'un gestionnaire sans ferme est refuse',
      sansFerme,
      '23514',
    );

    const operateurSansFerme = await probe(
      client,
      `select public.create_invitation('sans.ferme.op@test.invalid',
                                       'farm_operator')`,
    );
    expectEqual(
      'un gestionnaire sans ferme est refuse',
      operateurSansFerme,
      '23514',
    );

    const responsableAvecFerme = await probe(
      client,
      `select public.create_invitation('resp@test.invalid',
                                       'farm_manager', $1)`,
      [ids.farmA1],
    );
    expectEqual(
      'un responsable rattache a une ferme est refuse',
      responsableAvecFerme,
      '23514',
    );

    await client.query('savepoint scope_ok');
    const responsable = await client.query(
      `select public.create_invitation('resp.ok@test.invalid',
                                       'farm_manager') as r`,
    );
    check(
      'un responsable sans ferme est accepte',
      responsable.rows[0].r.invitation_id != null,
      'aucune invitation creee',
    );
    await client.query('rollback to savepoint scope_ok');
    await client.query('release savepoint scope_ok');
  });

  // ===================================================================
  group('Cas A : administrateur plateforme');
  // ===================================================================

  await asUser(client, ids.platform, async () => {
    const context = await contextOf(client);

    expectEqual('il est authentifie', context.authenticated, true);
    expectEqual(
      'il est reconnu comme membre de la plateforme',
      context.is_platform_admin,
      true,
    );
    expectEqual(
      "il n'appartient a aucune organisation cliente",
      context.organization_id,
      null,
    );
    expectEqual(
      "il n'a acces a aucune ferme",
      JSON.stringify(context.farm_ids),
      '[]',
    );

    // Le point central de l'ADR-004 : le statut plateforme n'ouvre AUCUN
    // acces aux donnees operationnelles.
    const collections = await client.query(
      `select count(*)::int as n from public.egg_collections where organization_id <> '${ids.demoOrg}'`,
    );
    expectEqual(
      "son statut ne lui ouvre pas les donnees operationnelles",
      collections.rows[0].n,
      0,
    );

    // Sans organisation active, il ne peut pas inviter.
    const invite = await callOrCode(
      client,
      `select public.create_invitation('x@test.invalid', 'farm_operator', $1) as r`,
      [ids.farmA1],
    );
    expectEqual(
      "il ne peut pas inviter faute d'organisation",
      invite.code,
      DENIED,
    );
  });

  // ===================================================================
  group("Cas B : responsable d'organisation");
  // ===================================================================

  await asUser(client, ids.aManager, async () => {
    const context = await contextOf(client);

    expectEqual(
      'son organisation est resolue par le serveur',
      context.organization_id,
      ids.orgA,
    );
    expectEqual('son role est resolu', context.role, 'farm_manager');
    expectEqual('son statut est actif', context.status, 'active');
    expectEqual(
      "il n'est pas membre de la plateforme",
      context.is_platform_admin,
      false,
    );
    check(
      "le nom de l'organisation accompagne le contexte",
      context.organization_name === 'Organisation Alpha',
      `obtenu ${context.organization_name}`,
    );

    // Le contexte doit dire exactement ce que RLS accorde. C'est la
    // propriete qui rend l'interface fiable.
    const visible = await client.query(
      `select id from public.farms where organization_id <> '${ids.demoOrg}' order by id`,
    );
    const fromRls = visible.rows.map((r) => r.id).sort();
    const fromContext = [...context.farm_ids].sort();
    expectEqual(
      'les fermes du contexte sont exactement celles que RLS laisse voir',
      fromContext.join(','),
      fromRls.join(','),
    );
    expectEqual(
      'un responsable voit les deux fermes de son organisation',
      fromContext.length,
      2,
    );

    // Isolation : membres et invitations de son organisation seulement.
    const members = await client.query(
      `select count(*)::int as n from public.organization_members
       where organization_id = $1`,
      [ids.orgB],
    );
    expectEqual("il ne voit aucun membre de l'organisation B", members.rows[0].n, 0);

    const invitations = await client.query(
      `select count(*)::int as n from public.invitations
       where organization_id = $1`,
      [ids.orgB],
    );
    expectEqual(
      "il ne voit aucune invitation de l'organisation B",
      invitations.rows[0].n,
      0,
    );

    const own = await client.query(
      `select count(*)::int as n from public.invitations
       where organization_id = $1`,
      [ids.orgA],
    );
    check(
      'il voit les invitations de sa propre organisation',
      own.rows[0].n > 0,
      `${own.rows[0].n} invitation(s)`,
    );
  });

  // ===================================================================
  group('Cas C : role limite dans la meme organisation');
  // ===================================================================

  await asUser(client, ids.aOperator, async () => {
    const context = await contextOf(client);

    expectEqual(
      'son organisation est resolue',
      context.organization_id,
      ids.orgA,
    );
    expectEqual(
      'son perimetre se limite a la ferme ou il est rattache',
      context.farm_ids.length,
      1,
    );
    expectEqual(
      'et c est bien la ferme A1',
      context.farm_ids[0],
      ids.farmA1,
    );

    const invitations = await client.query(
      `select count(*)::int as n from public.invitations`,
    );
    expectEqual(
      'un gestionnaire ne lit pas les invitations',
      invitations.rows[0].n,
      0,
    );

    const invite = await callOrCode(
      client,
      `select public.create_invitation('x@test.invalid', 'farm_operator', $1) as r`,
      [ids.farmA1],
    );
    expectEqual(
      'un gestionnaire ne peut pas inviter',
      invite.code,
      DENIED,
    );
  });

  await asUser(client, ids.aOperator2, async () => {
    const invite = await callOrCode(
      client,
      `select public.create_invitation('x@test.invalid', 'farm_operator', $1) as r`,
      [ids.farmA1],
    );
    expectEqual('un second gestionnaire ne peut pas inviter', invite.code, DENIED);
  });

  // ===================================================================
  group('Cas D : utilisateur sans organisation');
  // ===================================================================

  await asUser(client, ids.orphan, async () => {
    const context = await contextOf(client);

    expectEqual('il est bien authentifie', context.authenticated, true);
    expectEqual(
      "il n'a aucune organisation",
      context.organization_id,
      null,
    );
    expectEqual(
      "il n'est pas membre de la plateforme",
      context.is_platform_admin,
      false,
    );
    expectEqual('il n a aucun role', context.role, null);
    expectEqual(
      "aucun acces implicite n'est accorde",
      JSON.stringify(context.farm_ids),
      '[]',
    );
  });

  // Un membre suspendu doit obtenir le meme contexte qu'un utilisateur
  // sans organisation : son appartenance existe, elle n'ouvre rien.
  await asUser(client, ids.aSuspended, async () => {
    const context = await contextOf(client);
    expectEqual(
      'un membre suspendu obtient un contexte sans organisation',
      context.organization_id,
      null,
    );
  });

  // ===================================================================
  group('Cas E : visiteur non authentifie');
  // ===================================================================

  await asAnon(client, async () => {
    const code = await expectDenied(
      client,
      'select public.current_user_context()',
    );
    expectEqual('anon ne peut pas resoudre de contexte', code, DENIED);

    const invite = await expectDenied(
      client,
      `select public.create_invitation('x@test.invalid', 'farm_operator', $1)`,
      [ids.farmA1],
    );
    expectEqual('anon ne peut pas inviter', invite, DENIED);

    const accept = await expectDenied(
      client,
      `select public.accept_invitation('jeton')`,
    );
    expectEqual('anon ne peut pas accepter une invitation', accept, DENIED);
  });

  // ===================================================================
  group('Invitations : creation');
  // ===================================================================

  let issuedToken;

  await asUser(client, ids.aManager, async () => {
    await client.query('savepoint invite');

    const created = await client.query(
      `select public.create_invitation(
         'nouveau.collegue@test.invalid', 'farm_operator', $1
       ) as r`,
      [ids.farmA1],
    );
    const payload = created.rows[0].r;
    issuedToken = payload.token;

    check(
      'la creation retourne un jeton en clair, une seule fois',
      typeof payload.token === 'string' && payload.token.length === 64,
      `jeton de ${payload.token?.length} caracteres`,
    );

    // Le jeton en clair ne doit exister nulle part en base.
    const stored = await client.query(
      `select token_hash from public.invitations where id = $1`,
      [payload.invitation_id],
    );
    check(
      "le jeton n'est jamais stocke en clair",
      stored.rows[0].token_hash !== payload.token,
      'le jeton en clair figure en base',
    );
    expectEqual(
      "seule son empreinte SHA-256 est conservee",
      stored.rows[0].token_hash.length,
      64,
    );

    // Inviter une adresse deja membre n'a pas de sens.
    const duplicate = await callOrCode(
      client,
      `select public.create_invitation('operator.a@test.invalid', 'farm_operator', $1) as r`,
      [ids.farmA1],
    );
    expectEqual(
      'inviter une adresse deja membre est refuse',
      duplicate.code,
      '23505',
    );

    // Reinviter la meme adresse revoque l'invitation precedente plutot
    // que de heurter l'index unique partiel.
    const again = await client.query(
      `select public.create_invitation(
         'nouveau.collegue@test.invalid', 'farm_operator', $1
       ) as r`,
      [ids.farmA1],
    );
    check(
      'reinviter la meme adresse fonctionne et revoque la precedente',
      again.rows[0].r.token !== payload.token,
    );
    const revoked = await client.query(
      `select count(*)::int as n from public.invitations
       where email = 'nouveau.collegue@test.invalid' and status = 'revoked'`,
    );
    expectEqual(
      "l'invitation precedente passe en revoquee",
      revoked.rows[0].n,
      1,
    );

    await client.query('rollback to savepoint invite');
    await client.query('release savepoint invite');
  });

  // ===================================================================
  group('Invitations : acceptation');
  // ===================================================================

  await asUser(client, ids.aManager, async () => {
    const created = await client.query(
      `select public.create_invitation('orphelin@test.invalid', 'farm_operator', $1) as r`,
      [ids.farmA1],
    );
    issuedToken = created.rows[0].r.token;
  });

  // Un jeton valide ne vaut que pour l'adresse invitee. Sans ce controle,
  // quiconque met la main sur un jeton rejoint l'organisation.
  await asUser(client, ids.aOperator2, async () => {
    const wrongPerson = await callOrCode(
      client,
      'select public.accept_invitation($1) as r',
      [issuedToken],
    );
    expectEqual(
      "un jeton ne vaut pas pour un autre compte que celui invite",
      wrongPerson.code,
      DENIED,
    );
  });

  await asUser(client, ids.orphan, async () => {
    const unknown = await callOrCode(
      client,
      'select public.accept_invitation($1) as r',
      ['jeton-inexistant'],
    );
    expectEqual('un jeton inconnu est refuse', unknown.code, DENIED);

    const accepted = await client.query(
      'select public.accept_invitation($1) as r',
      [issuedToken],
    );
    expectEqual(
      "l'invite rejoint la bonne organisation",
      accepted.rows[0].r.organization_id,
      ids.orgA,
    );

    // Le contexte doit refleter immediatement la nouvelle appartenance.
    const context = await contextOf(client);
    expectEqual(
      "son contexte reflete aussitot l'appartenance",
      context.organization_id,
      ids.orgA,
    );
    expectEqual('avec le role invite', context.role, 'farm_operator');
    expectEqual(
      'et le perimetre ferme prevu par l invitation',
      context.farm_ids.length,
      1,
    );

    // Un jeton ne sert qu'une fois.
    const replay = await callOrCode(
      client,
      'select public.accept_invitation($1) as r',
      [issuedToken],
    );
    check(
      "un jeton deja utilise ne fonctionne plus",
      !replay.ok,
      'le rejeu a reussi',
    );
  });

  // ===================================================================
  group('Le parcours complet, de l invitation au perimetre');
  // ===================================================================
  //
  // CE GROUPE REJOUE CE QUE VIT L INVITE, et il existe parce que le
  // symptome etait toujours le meme, « Aucun acces », quelle que soit
  // l etape qui avait manque. Chaque parcours va donc jusqu au CONTEXTE :
  // c est lui que le routeur lit pour choisir un ecran d accueil, et un
  // contexte sans organisation est exactement ce qui produit cet ecran.

  /// Cree un compte confirme, comme le fait GoTrue au clic du lien.
  async function nouveauCompte(email) {
    const created = await client.query(
      `insert into auth.users
         (id, instance_id, aud, role, email, email_confirmed_at)
       values (gen_random_uuid(), '00000000-0000-0000-0000-000000000000',
               'authenticated', 'authenticated', $1, now())
       returning id`,
      [email],
    );
    return created.rows[0].id;
  }

  // --- Parcours 1 : la plateforme ouvre un client -----------------------
  {
    let ouverture;
    await asUser(client, ids.platform, async () => {
      const created = await client.query(
        `select public.provision_organization(
           'Ferme Kankan SA', 'responsable.kankan@test.invalid', 'Ferme Kankan'
         ) as r`,
      );
      ouverture = created.rows[0].r;
    });

    check(
      'l ouverture cree l organisation, sa ferme et l invitation',
      !!ouverture.organization_id &&
        !!ouverture.farm_id &&
        !!ouverture.invitation?.token,
      JSON.stringify(ouverture).slice(0, 160),
    );

    // Le responsable arbitre ENTRE ses fermes : son invitation ne porte
    // aucun rattachement, et `invitations_scope_guard` l exige.
    const invitation = await client.query(
      'select role, farm_id from public.invitations where id = $1',
      [ouverture.invitation.invitation_id],
    );
    expectEqual(
      'le responsable est invite comme farm_manager',
      invitation.rows[0].role,
      'farm_manager',
    );
    expectEqual('sans ferme de rattachement', invitation.rows[0].farm_id, null);

    const responsable = await nouveauCompte('responsable.kankan@test.invalid');

    await asUser(client, responsable, async () => {
      const accepted = await callOrCode(
        client,
        'select public.accept_invitation($1) as r',
        [ouverture.invitation.token],
      );
      check(
        'le responsable accepte son invitation',
        accepted.ok,
        `${accepted.code} ${accepted.message}`,
      );
      expectEqual(
        'et le serveur nomme l organisation rejointe',
        accepted.value?.r?.organization_name,
        'Ferme Kankan SA',
      );

      const context = await contextOf(client);

      // LA VERIFICATION QUI COMPTE. Un contexte sans organisation est ce
      // que le routeur traduit par « Aucun acces ».
      expectEqual(
        'son contexte porte l organisation ouverte pour lui',
        context.organization_id,
        ouverture.organization_id,
      );
      expectEqual('avec le role responsable', context.role, 'farm_manager');
      expectEqual('et une appartenance active', context.status, 'active');
      check(
        'la ferme creee avec l organisation est dans son perimetre',
        context.farm_ids.includes(ouverture.farm_id),
        `perimetre : ${JSON.stringify(context.farm_ids)}`,
      );
    });

    const appartenances = await client.query(
      `select count(*)::int as n from public.organization_members
       where user_id = $1`,
      [responsable],
    );
    expectEqual('une seule appartenance creee', appartenances.rows[0].n, 1);
  }

  // --- Parcours 2 : le responsable constitue son equipe -----------------
  //
  // Le seul role de terrain depuis l'ADR-020, et le seul qui se rattache
  // a une ferme, le point qui decide de tout dans ce parcours.
  for (const [role, libelle] of [
    ['farm_operator', 'gestionnaire de ferme'],
  ]) {
    const email = `${role}.recrue@test.invalid`;
    let token;

    await asUser(client, ids.aManager, async () => {
      const created = await client.query(
        'select public.create_invitation($1, $2, $3) as r',
        [email, role, ids.farmA1],
      );
      token = created.rows[0].r.token;
    });

    const recrue = await nouveauCompte(email);

    await asUser(client, recrue, async () => {
      // LIRE D ABORD. L ecran compose son formulaire de premiere
      // inscription avec ce que rend cette lecture, et n ecrit qu a la
      // validation : une invitation ne doit pas etre consommee par
      // quelqu un qui referme l onglet.
      const preview = await callOrCode(
        client,
        'select public.invitation_preview($1) as r',
        [token],
      );
      check(
        `la lecture decrit l invitation d un ${libelle}`,
        preview.ok,
        `${preview.code} ${preview.message}`,
      );
      expectEqual(
        'elle porte l adresse invitee',
        preview.value?.r?.email,
        email,
      );
      expectEqual('le role propose', preview.value?.r?.role, role);
      expectEqual(
        'et la ferme de rattachement',
        preview.value?.r?.farm_name,
        'Ferme Conakry',
      );
      expectEqual(
        'le compte neuf n a pas encore de nom',
        preview.value?.r?.profile_complete,
        false,
      );

    });

    // HORS IMPERSONATION : `invitations` est reservee au responsable, un
    // gestionnaire qui la lirait n obtiendrait aucune ligne, pas parce que la
    // lecture aurait consomme l invitation, mais parce que RLS la lui
    // cache. On la relit donc avec le role de session.
    const encorePending = await client.query(
      `select status from public.invitations
       where token_hash = encode(extensions.digest($1, 'sha256'), 'hex')`,
      [token],
    );
    expectEqual(
      'et la lecture ne consomme pas l invitation',
      encorePending.rows[0].status,
      'pending',
    );

    await asUser(client, recrue, async () => {
      const accepted = await callOrCode(
        client,
        'select public.accept_invitation($1) as r',
        [token],
      );
      check(
        `un ${libelle} accepte son invitation`,
        accepted.ok,
        `${accepted.code} ${accepted.message}`,
      );

      const context = await contextOf(client);
      expectEqual(
        `le ${libelle} rejoint l organisation de son responsable`,
        context.organization_id,
        ids.orgA,
      );
      expectEqual(`avec le role ${role}`, context.role, role);
      expectEqual(
        'et la seule ferme ou on l a rattache',
        JSON.stringify(context.farm_ids),
        JSON.stringify([ids.farmA1]),
      );
    });

    const rattachements = await client.query(
      'select count(*)::int as n from public.farm_members where user_id = $1',
      [recrue],
    );
    expectEqual(
      `un seul rattachement pour le ${libelle}`,
      rattachements.rows[0].n,
      1,
    );
  }

  // ===================================================================
  group('Une invitation qui ne peut plus servir le dit');
  // ===================================================================
  //
  // QUATRE REFUS, QUATRE CONDUITES. Une invitation expiree se redemande ;
  // une invitation deja acceptee veut dire qu on est deja membre et qu il
  // suffit de se connecter ; un jeton inconnu n a rien a offrir. Un code
  // unique obligeait l ecran a dire « expiree ou deja utilisee », donc a ne
  // rien dire du tout.

  {
    const email = 'expire@test.invalid';
    let token;
    let invitationId;

    await asUser(client, ids.aManager, async () => {
      const created = await client.query(
        'select public.create_invitation($1, $2, $3) as r',
        [email, 'farm_operator', ids.farmA1],
      );
      token = created.rows[0].r.token;
      invitationId = created.rows[0].r.invitation_id;
    });

    // Vieillie a la main : la contrainte `invitations_expiry_after_creation`
    // interdit de naitre deja expiree.
    await client.query(
      `update public.invitations
       set created_at = now() - interval '30 days',
           expires_at = now() - interval '1 day'
       where id = $1`,
      [invitationId],
    );

    const retardataire = await nouveauCompte(email);

    await asUser(client, retardataire, async () => {
      const refus = await callOrCode(
        client,
        'select public.accept_invitation($1) as r',
        [token],
      );
      expectEqual('une invitation expiree est refusee', refus.code, '22023');

      const context = await contextOf(client);
      expectEqual(
        'et le retardataire ne rejoint rien',
        context.organization_id,
        null,
      );
    });

    // LE STATUT NE BASCULE PAS, ET C EST ASSUME : une levee annule
    // l ecriture qui la precede. C est la purge qui emporte l invitation,
    // sur sa DATE et non sur son statut.
    await asUser(client, ids.aManager, async () => {
      await client.query('select public.purge_closed_invitations()');
    });
    const restante = await client.query(
      'select count(*)::int as n from public.invitations where id = $1',
      [invitationId],
    );
    expectEqual(
      'la purge emporte une invitation dont la date est passee',
      restante.rows[0].n,
      0,
    );
  }

  {
    const email = 'deux.fois@test.invalid';
    let token;

    await asUser(client, ids.aManager, async () => {
      const created = await client.query(
        'select public.create_invitation($1, $2, $3) as r',
        [email, 'farm_operator', ids.farmA1],
      );
      token = created.rows[0].r.token;
    });

    const membre = await nouveauCompte(email);

    await asUser(client, membre, async () => {
      await client.query('select public.accept_invitation($1)', [token]);

      const rejeu = await callOrCode(
        client,
        'select public.accept_invitation($1) as r',
        [token],
      );
      expectEqual(
        'une invitation deja acceptee se distingue d une expiree',
        rejeu.code,
        '55000',
      );

      // LE REFUS NE COUTE PAS L ACCES. Celui qui rouvre son lien est deja
      // membre : son contexte doit rester entier.
      const context = await contextOf(client);
      expectEqual(
        'celui qui rouvre son lien reste membre',
        context.organization_id,
        ids.orgA,
      );
    });

    const lignes = await client.query(
      `select
         (select count(*)::int from public.organization_members
          where user_id = $1) as membres,
         (select count(*)::int from public.farm_members
          where user_id = $1) as fermes`,
      [membre],
    );
    expectEqual('aucune appartenance en double', lignes.rows[0].membres, 1);
    expectEqual('aucun rattachement en double', lignes.rows[0].fermes, 1);
  }

  {
    const email = 'revoque@test.invalid';
    let token;

    await asUser(client, ids.aManager, async () => {
      const created = await client.query(
        'select public.create_invitation($1, $2, $3) as r',
        [email, 'farm_operator', ids.farmA1],
      );
      token = created.rows[0].r.token;
      await client.query(
        `update public.invitations set status = 'revoked' where id = $1`,
        [created.rows[0].r.invitation_id],
      );
    });

    const ecarte = await nouveauCompte(email);
    await asUser(client, ecarte, async () => {
      const refus = await callOrCode(
        client,
        'select public.accept_invitation($1) as r',
        [token],
      );
      expectEqual('une invitation revoquee est refusee', refus.code, '55000');
    });
  }

  {
    // Le jeton prouve qu on a recu le courriel. Il ne prouve pas qu on est
    // titulaire de l adresse.
    let token;
    await asUser(client, ids.aManager, async () => {
      const created = await client.query(
        'select public.create_invitation($1, $2, $3) as r',
        ['jamais.confirme@test.invalid', 'farm_operator', ids.farmA1],
      );
      token = created.rows[0].r.token;
    });

    await asUser(client, ids.unconfirmed, async () => {
      const refus = await callOrCode(
        client,
        'select public.accept_invitation($1) as r',
        [token],
      );
      expectEqual(
        'un compte dont l adresse n est pas confirmee est refuse',
        refus.code,
        DENIED,
      );
    });
  }

  {
    // `current_user_context()` ne retient qu UNE appartenance active. Une
    // seconde ligne ne serait donc jamais lue : l invite verrait son
    // ancienne organisation, et le responsable qui l a invite le croirait
    // entre.
    let token;
    await asUser(client, ids.aManager, async () => {
      const created = await client.query(
        'select public.create_invitation($1, $2, $3) as r',
        ['manager.b@test.invalid', 'farm_operator', ids.farmA1],
      );
      token = created.rows[0].r.token;
    });

    await asUser(client, ids.bManager, async () => {
      const refus = await callOrCode(
        client,
        'select public.accept_invitation($1) as r',
        [token],
      );
      expectEqual(
        'un compte deja actif ailleurs ne rejoint pas une seconde organisation',
        refus.code,
        '23505',
      );

      const context = await contextOf(client);
      expectEqual(
        'et son organisation d origine ne bouge pas',
        context.organization_id,
        ids.orgB,
      );
    });

    const doublon = await client.query(
      `select count(*)::int as n from public.organization_members
       where user_id = $1`,
      [ids.bManager],
    );
    expectEqual('aucune seconde appartenance creee', doublon.rows[0].n, 1);
  }

  // ===================================================================
  group('Invitations : ce qu un client ne peut pas faire');
  // ===================================================================

  await asUser(client, ids.aManager, async () => {
    // Un responsable ne doit pas pouvoir declarer une invitation acceptee
    // sans jeton : seule `accept_invitation` le peut.
    //
    // La clause `with check` de la policy LEVE une erreur, contrairement a
    // `using` qui se contente de filtrer les lignes. C'est le
    // comportement voulu : la tentative doit etre bruyante.
    const forced = await expectDenied(
      client,
      `update public.invitations
       set status = 'accepted', accepted_at = now(), accepted_by = $1
       where organization_id = $2 and status = 'pending'`,
      [ids.aManager, ids.orgA],
    );
    expectEqual(
      "un responsable ne peut pas marquer une invitation acceptee",
      forced,
      DENIED,
    );

    // La revocation, elle, lui appartient.
    await client.query('savepoint revoke');
    const revoked = await client.query(
      `update public.invitations set status = 'revoked'
       where organization_id = $1 and status = 'pending'`,
      [ids.orgA],
    );
    check(
      'il peut revoquer une invitation en attente',
      revoked.rowCount > 0,
      `${revoked.rowCount} ligne(s)`,
    );
    await client.query('rollback to savepoint revoke');
    await client.query('release savepoint revoke');
  });

  await asUser(client, ids.bManager, async () => {
    const cross = await client.query(
      `update public.invitations set status = 'revoked'
       where organization_id = $1`,
      [ids.orgA],
    );
    expectEqual(
      "le responsable de B ne touche pas aux invitations de A",
      cross.rowCount,
      0,
    );
  });
}
