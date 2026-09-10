// Garde-fous sur les changements d'appartenance.
//
// RLS decide QUI peut ecrire. Ces triggers decident ce qui doit rester
// vrai APRES l'ecriture. Les deux invariants testes ici ne sont pas
// exprimables en policy, parce qu'ils portent sur la transition et non
// sur la ligne :
//
//   - nul ne reduit son propre acces ;
//   - une organisation garde toujours un responsable actif ;
//   - le role retire par l'ADR-020 ne s'attribue plus.
//
// Le second protege d'un etat irreparable : une organisation sans
// responsable actif ne peut plus inviter, ni gerer ses comptes, ni
// rattacher une ferme. Aucun de ses membres ne peut l'en sortir.

import { asUser, check, expectEqual, group } from './harness.mjs';
import { ids } from './fixtures.mjs';

const DENIED = '42501';
const VIOLATION = '23514';

/**
 * Execute une ecriture, retourne son issue, puis **annule toujours**.
 *
 * Les sondes qui reussissent modifient l'appartenance : les laisser en
 * place fausserait les sondes suivantes, qui comptent les responsables
 * actifs. Chaque sonde doit donc partir du meme etat.
 */
async function probe(client, sql, params = []) {
  await client.query('savepoint guard');
  try {
    const result = await client.query(sql, params);
    await client.query('rollback to savepoint guard');
    await client.query('release savepoint guard');
    return { ok: true, rowCount: result.rowCount };
  } catch (error) {
    await client.query('rollback to savepoint guard');
    await client.query('release savepoint guard');
    return { ok: false, rowCount: 0, code: error.code, message: error.message };
  }
}

// Un refus RLS sur un UPDATE ne leve rien : la clause `using` ecarte la
// ligne, et la commande touche zero ligne. Un trigger, lui, leve. Les
// deux sont des refus, et il faut les reconnaitre tous les deux.
//
// Symetriquement, une autorisation doit avoir REELLEMENT modifie une
// ligne : sans ce controle, une sonde qui n'atteint rien passerait pour
// un succes et le test ne prouverait plus rien.
const allowed = (r) => r.ok && r.rowCount > 0;
const blocked = (r) => !r.ok || r.rowCount === 0;

const why = (r) =>
  r.ok ? `${r.rowCount} ligne(s) modifiee(s)` : (r.message ?? r.code ?? '');

const setStatus = `update public.organization_members
                   set status = $2 where user_id = $1`;
const setRole = `update public.organization_members
                 set role = $2 where user_id = $1`;

export async function run(client) {
  // ===================================================================
  group('Garde-fou : nul ne reduit son propre acces');
  // ===================================================================

  await asUser(client, ids.aManager, async () => {
    const selfSuspend = await probe(client, setStatus, [
      ids.aManager,
      'suspended',
    ]);
    expectEqual(
      'un responsable ne peut pas se suspendre lui-meme',
      selfSuspend.code,
      DENIED,
    );

    const selfDemote = await probe(client, setRole, [
      ids.aManager,
      'farm_operator',
    ]);
    expectEqual(
      'un responsable ne peut pas modifier son propre role',
      selfDemote.code,
      DENIED,
    );

    // Controle : la regle ne doit pas deborder sur les autres membres,
    // sinon elle bloquerait l'administration qu'elle est censee proteger.
    const promoteOther = await probe(client, setRole, [
      ids.aOperator,
      'farm_manager',
    ]);
    check(
      'il peut promouvoir un autre membre',
      allowed(promoteOther),
      why(promoteOther),
    );

    const suspendOther = await probe(client, setStatus, [
      ids.aOperator2,
      'suspended',
    ]);
    check(
      'il peut suspendre un autre membre',
      allowed(suspendOther),
      why(suspendOther),
    );
  });

  // S'auto-promouvoir serait une elevation de privilege. Le refus vaut
  // dans les deux sens, pas seulement vers le bas.
  //
  // Note : ici c'est la policy qui refuse en premier, un farm_operator
  // n'ayant aucun droit d'ecriture sur `organization_members`. Le trigger
  // est la seconde ligne, pour le jour ou la matrice s'elargirait.
  await asUser(client, ids.aOperator, async () => {
    const selfPromote = await probe(client, setRole, [
      ids.aOperator,
      'farm_manager',
    ]);
    check(
      "un gestionnaire ne peut pas s'auto-promouvoir",
      blocked(selfPromote),
      why(selfPromote),
    );
  });

  // ===================================================================
  group('Garde-fou : une organisation garde un responsable actif');
  // ===================================================================

  // L'organisation A ne compte qu'un seul responsable actif. La policy
  // autorise l'equipe plateforme a modifier ce membre : c'est le chemin
  // par lequel l'organisation pourrait reellement etre condamnee.
  await asUser(client, ids.platform, async () => {
    const suspendLast = await probe(client, setStatus, [
      ids.aManager,
      'suspended',
    ]);
    expectEqual(
      'suspendre le dernier responsable actif est refuse',
      suspendLast.code,
      VIOLATION,
    );

    const demoteLast = await probe(client, setRole, [
      ids.aManager,
      'farm_operator',
    ]);
    expectEqual(
      'retrograder le dernier responsable actif est refuse',
      demoteLast.code,
      VIOLATION,
    );
  });

  // Une fois la releve assuree, le depart redevient possible. C'est ce
  // qui distingue un garde-fou d'un blocage : il interdit l'etat mort,
  // pas l'operation.
  await client.query('savepoint handover');

  await asUser(client, ids.aManager, async () => {
    await client.query(setRole, [ids.aOperator, 'farm_manager']);
  });

  await asUser(client, ids.aOperator, async () => {
    const departure = await probe(client, setStatus, [
      ids.aManager,
      'suspended',
    ]);
    check(
      'apres passation, le predecesseur peut etre retire',
      allowed(departure),
      why(departure),
    );
  });

  await client.query('rollback to savepoint handover');
  await client.query('release savepoint handover');

  // ===================================================================
  group('Garde-fou : la reactivation reste possible');
  // ===================================================================

  // Non-regression. Un garde-fou ecrit « un membre ne touche pas sa
  // propre ligne » aurait ete plus simple, mais il aurait fige les
  // suspendus dans leur etat. Celui-ci porte sur le SENS du changement :
  // reduire son acces est refuse, le reste passe.
  await asUser(client, ids.aManager, async () => {
    const reactivate = await probe(client, setStatus, [
      ids.aSuspended,
      'active',
    ]);
    check(
      'un responsable peut reactiver un membre suspendu',
      allowed(reactivate),
      why(reactivate),
    );
  });

  // Et le suspendu ne se reactive pas lui-meme : la policy le refuse,
  // puisqu'il n'est pas responsable. C'est bien le serveur qui tranche,
  // pas l'absence de bouton dans l'interface.
  await asUser(client, ids.aSuspended, async () => {
    const selfReactivate = await probe(client, setStatus, [
      ids.aSuspended,
      'active',
    ]);
    check(
      'un membre suspendu ne se reactive pas lui-meme',
      blocked(selfReactivate),
      why(selfReactivate),
    );
  });

  // `create_invitation` refuse toute adresse deja membre, suspendue
  // comprise : la reactivation ne passe donc jamais par une nouvelle
  // invitation. Verifie ici pour que la regle reste explicite si
  // quelqu'un envisage un jour l'autre chemin.
  await asUser(client, ids.aManager, async () => {
    const reinvite = await probe(
      client,
      `select public.create_invitation('suspended.a@test.invalid',
                                       'farm_operator', $1)`,
    [ids.farmA1],
    );
    expectEqual(
      'un membre existant ne peut pas etre reinvite',
      reinvite.code,
      '23505',
    );
  });

  // ===================================================================
  group('Garde-fou : le role agent terrain ne s attribue plus');
  // ===================================================================
  //
  // `public.org_role` contient toujours `field_agent` : `audit_log`
  // porte des lignes qui le nomment, et un journal n'efface pas ce qui
  // etait vrai. La valeur reste donc ACCEPTEE PAR LE TYPE, ce qui rend ce
  // garde-fou necessaire -- sans lui, un appel direct recreerait un compte
  // qu'aucune policy ne reconnait, donc un produit vide sans message.
  //
  // Le refus doit valoir sur les deux chemins : l'appartenance et
  // l'invitation, `security definer` comprise.

  const RETIRE = '22023';

  await asUser(client, ids.aManager, async () => {
    const retrograde = await probe(client, setRole, [
      ids.aOperator,
      'field_agent',
    ]);
    expectEqual(
      'un responsable ne retrograde personne en agent terrain',
      retrograde.code,
      RETIRE,
    );

    const invite = await probe(
      client,
      `select public.create_invitation('recrue.agent@test.invalid',
                                       'field_agent', $1)`,
      [ids.farmA1],
    );
    expectEqual(
      'on n invite plus personne comme agent terrain',
      invite.code,
      RETIRE,
    );
  });
}
