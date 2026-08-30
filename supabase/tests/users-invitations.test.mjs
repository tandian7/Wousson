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
      'select count(*)::int as n from public.egg_collections',
    );
    expectEqual(
      "son statut ne lui ouvre pas les donnees operationnelles",
      collections.rows[0].n,
      0,
    );

    // Sans organisation active, il ne peut pas inviter.
    const invite = await callOrCode(
      client,
      `select public.create_invitation('x@test.invalid', 'field_agent') as r`,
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
      'select id from public.farms order by id',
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
      `select public.create_invitation('x@test.invalid', 'field_agent') as r`,
    );
    expectEqual(
      'un gestionnaire ne peut pas inviter',
      invite.code,
      DENIED,
    );
  });

  await asUser(client, ids.aAgent, async () => {
    const invite = await callOrCode(
      client,
      `select public.create_invitation('x@test.invalid', 'field_agent') as r`,
    );
    expectEqual('un agent terrain ne peut pas inviter', invite.code, DENIED);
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
      `select public.create_invitation('x@test.invalid', 'field_agent')`,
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
      `select public.create_invitation('operator.a@test.invalid', 'field_agent') as r`,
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
         'nouveau.collegue@test.invalid', 'field_agent'
       ) as r`,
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
      `select public.create_invitation('orphelin@test.invalid', 'field_agent', $1) as r`,
      [ids.farmA1],
    );
    issuedToken = created.rows[0].r.token;
  });

  // Un jeton valide ne vaut que pour l'adresse invitee. Sans ce controle,
  // quiconque met la main sur un jeton rejoint l'organisation.
  await asUser(client, ids.aAgent, async () => {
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
    expectEqual('avec le role invite', context.role, 'field_agent');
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
