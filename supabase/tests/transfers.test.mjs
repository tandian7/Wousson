// Transferts entre fermes.
//
// LE DEFAUT QUE CES TESTS FIGENT : l'application proposait le geste, la
// contrainte `livestock_events_transfer_consistency` le refusait, et
// personne ne s'en apercevait avant d'essayer. Un transfert n'existe que
// s'il a ses DEUX cotes ; ce fichier verifie qu'ils naissent ensemble,
// qu'ils portent le meme groupe, et qu'un rejeu n'en cree pas un second.

import { asUser, check, expectEqual, group } from './harness.mjs';
import { ids } from './fixtures.mjs';

const DENIED = '42501';
const REFUSED = '22023';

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

const transfer = (client, from, to, quantity, operationId) =>
  callOrCode(
    client,
    `select public.record_farm_transfer($1, $2, $3, current_date, $4)
              as v`,
    [from, to, quantity, operationId],
  );

const eventsOf = async (client, groupId) =>
  (
    await client.query(
      `select farm_id, event_type, quantity, counterpart_farm_id
         from public.livestock_events
        where transfer_group_id = $1
        order by event_type`,
      [groupId],
    )
  ).rows;

export async function run(client) {
  // ===================================================================
  group('Un transfert a toujours ses deux cotes');
  // ===================================================================

  // LA PORTE ETAIT MUREE. Une insertion directe, telle que l'application
  // la faisait, part en violation de contrainte. Ce test dit pourquoi la
  // fonction existe.
  const brut = await asUser(client, ids.aManager, () =>
    callOrCode(
      client,
      `insert into public.livestock_events
         (organization_id, farm_id, category, event_type, quantity, occurred_on,
          operation_id)
       values ($1, $2, 'layer', 'transfer_out', 5, current_date, gen_random_uuid())`,
      [ids.orgA, ids.farmA1],
    ),
  );
  check(
    'un transfert sans groupe ni contrepartie est refuse',
    !brut.ok && brut.code === '23514',
    brut.code ?? 'accepte',
  );

  const operation = '11111111-1111-4111-8111-111111111111';
  const fait = await asUser(client, ids.aManager, () =>
    transfer(client, ids.farmA1, ids.farmA2, 40, operation),
  );
  check('le responsable enregistre un transfert', fait.ok, fait.code ?? '');

  const groupe = fait.value.v.transfer_group_id;
  const lignes = await eventsOf(client, groupe);

  expectEqual('deux evenements, pas un', lignes.length, 2);
  expectEqual('un entrant', lignes[0].event_type, 'transfer_in');
  expectEqual('un sortant', lignes[1].event_type, 'transfer_out');
  check(
    'chacun designe l autre ferme',
    lignes[0].counterpart_farm_id === ids.farmA1 &&
      lignes[1].counterpart_farm_id === ids.farmA2,
    `${lignes[0].counterpart_farm_id} / ${lignes[1].counterpart_farm_id}`,
  );

  // ===================================================================
  group('L effectif suit des deux cotes');
  // ===================================================================

  const effectifDe = async (farm) =>
    Number(
      (
        await client.query(
          'select current_count as n from public.farm_populations where farm_id = $1',
          [farm],
        )
      ).rows[0]?.n ?? 0,
    );

  // Ferme Conakry : 1000 arrivees, 12 mortes, 40 parties.
  expectEqual('la ferme d origine a perdu les poules', await effectifDe(ids.farmA1), 948);
  expectEqual('la ferme de destination les a recues', await effectifDe(ids.farmA2), 40);

  // ===================================================================
  group('Rejoue, il ne se dedouble pas');
  // ===================================================================

  // RESEAU COUPE AU MAUVAIS MOMENT, BOUTON TOUCHE DEUX FOIS. Sans cette
  // garde, quarante poules seraient comptees deux fois dans les deux
  // fermes -- et l'effectif de l'organisation deviendrait faux sans que
  // rien ne le signale.
  const rejeu = await asUser(client, ids.aManager, () =>
    transfer(client, ids.farmA1, ids.farmA2, 40, operation),
  );
  check('un rejeu est accepte sans rien creer', rejeu.ok, rejeu.code ?? '');
  expectEqual('et il le dit', rejeu.value.v.created, false);
  expectEqual(
    'il rend le meme groupe',
    rejeu.value.v.transfer_group_id,
    groupe,
  );
  expectEqual("l effectif n a pas bouge", await effectifDe(ids.farmA1), 948);

  // ===================================================================
  group('Ce que la fonction refuse');
  // ===================================================================

  const cas = [
    ['une ferme vers elle-meme', ids.farmA1, ids.farmA1, 5, REFUSED],
    ['une quantite nulle', ids.farmA1, ids.farmA2, 0, REFUSED],
    // PLUS DE POULES QU'IL N'Y EN A : l'effectif passerait sous zero, ce
    // qui n'a aucun sens et fausserait tous les taux qui en dependent.
    ['plus que l effectif present', ids.farmA1, ids.farmA2, 99999, REFUSED],
    // LA FRONTIERE D'ORGANISATION. Ferme Labe appartient a l'organisation
    // B : l'y envoyer ferait fuiter un effectif d'un client a l'autre.
    ['vers une autre organisation', ids.farmA1, ids.farmB1, 5, DENIED],
  ];

  for (const [libelle, from, to, quantity, code] of cas) {
    const essai = await asUser(client, ids.aManager, () =>
      transfer(client, from, to, quantity, crypto.randomUUID()),
    );
    check(
      `${libelle} : refuse`,
      !essai.ok && essai.code === code,
      `${essai.code ?? 'accepte'} au lieu de ${code}`,
    );
  }

  // ===================================================================
  group('Qui peut transferer');
  // ===================================================================

  // Le gestionnaire enregistre les mouvements du cheptel. Le temoin de
  // refus etait l'agent terrain, retire par l'ADR-020 : c'est desormais
  // un gestionnaire suspendu, qui garde son role et perd ses droits.
  const parLeGestionnaire = await asUser(client, ids.aOperator, () =>
    transfer(client, ids.farmA1, ids.farmA2, 5, crypto.randomUUID()),
  );
  check(
    'le gestionnaire transfere',
    parLeGestionnaire.ok,
    parLeGestionnaire.code ?? '',
  );

  const parLeSuspendu = await asUser(client, ids.aSuspended, () =>
    transfer(client, ids.farmA1, ids.farmA2, 5, crypto.randomUUID()),
  );
  check(
    'un gestionnaire suspendu ne transfere pas',
    !parLeSuspendu.ok && parLeSuspendu.code === DENIED,
    parLeSuspendu.code ?? 'accepte',
  );

  const parLAutreOrg = await asUser(client, ids.bManager, () =>
    transfer(client, ids.farmA1, ids.farmA2, 5, crypto.randomUUID()),
  );
  check(
    'une autre organisation ne transfere rien chez le voisin',
    !parLAutreOrg.ok && parLAutreOrg.code === DENIED,
    parLAutreOrg.code ?? 'accepte',
  );
}
