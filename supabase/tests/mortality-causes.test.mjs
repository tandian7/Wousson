// Causes de mortalite : vocabulaire de terrain, par organisation.
//
// Elles vivaient en dur dans un widget Flutter. Les faire descendre en base
// pose trois questions que ces tests tranchent : qui les lit, qui les
// modifie, et une organisation voit-elle celles d'une autre.

import { asAnon, asUser, check, expectEqual, group } from './harness.mjs';
import { ids } from './fixtures.mjs';

const DENIED = '42501';

async function attempt(client, sql, params = []) {
  await client.query('savepoint causes');
  try {
    const result = await client.query(sql, params);
    await client.query('rollback to savepoint causes');
    await client.query('release savepoint causes');
    return { ok: true, rowCount: result.rowCount };
  } catch (error) {
    await client.query('rollback to savepoint causes');
    await client.query('release savepoint causes');
    return { ok: false, rowCount: 0, code: error.code };
  }
}

export async function run(client) {
  // ===================================================================
  group('Toute organisation nait avec ses causes');
  // ===================================================================

  const seeded = await client.query(
    `select count(*)::int as n from public.mortality_causes
     where organization_id = $1`,
    [ids.orgA],
  );
  expectEqual(
    'cinq causes par defaut, posees par declencheur',
    seeded.rows[0].n,
    5,
  );

  // Le declencheur, pas l'appelant : une organisation creee par un script
  // ou par une migration doit en recevoir autant qu'une creee par la
  // console.
  await client.query('savepoint fresh_org');
  const fresh = await client.query(
    `insert into public.organizations (name, slug)
     values ('Nouvelle ferme', 'nouvelle-ferme-test') returning id`,
  );
  const freshCauses = await client.query(
    `select count(*)::int as n from public.mortality_causes
     where organization_id = $1`,
    [fresh.rows[0].id],
  );
  expectEqual(
    'une organisation creee directement en base en recoit aussi',
    freshCauses.rows[0].n,
    5,
  );
  await client.query('rollback to savepoint fresh_org');
  await client.query('release savepoint fresh_org');

  // ===================================================================
  group('Qui lit, qui ecrit');
  // ===================================================================

  // Le gestionnaire en a besoin pour saisir : sans lecture, son ecran de
  // declaration n'aurait rien a proposer.
  await asUser(client, ids.aOperator2, async () => {
    const visible = await client.query(
      `select count(*)::int as n from public.mortality_causes where organization_id <> '${ids.demoOrg}'`,
    );
    check(
      'un gestionnaire lit les causes, pour pouvoir declarer',
      visible.rows[0].n === 5,
      `${visible.rows[0].n} cause(s) visible(s)`,
    );

    const added = await attempt(
      client,
      `insert into public.mortality_causes (organization_id, label)
       values ($1, 'Invente par le gestionnaire')`,
      [ids.orgA],
    );
    expectEqual(
      "un gestionnaire ne definit pas le vocabulaire",
      added.code,
      DENIED,
    );
  });

  await asUser(client, ids.aOperator, async () => {
    const added = await attempt(
      client,
      `insert into public.mortality_causes (organization_id, label)
       values ($1, 'Invente par le gestionnaire')`,
      [ids.orgA],
    );
    expectEqual(
      'un gestionnaire non plus',
      added.code,
      DENIED,
    );
  });

  // Definir le vocabulaire de sa ferme est un acte de decision, au meme
  // titre qu'ouvrir un lot.
  await asUser(client, ids.aManager, async () => {
    const added = await attempt(
      client,
      `insert into public.mortality_causes (organization_id, label)
       values ($1, 'Vol')`,
      [ids.orgA],
    );
    check(
      'le responsable ajoute une cause',
      added.ok,
      added.ok ? '' : `refuse : ${added.code}`,
    );

    const deleted = await attempt(
      client,
      'delete from public.mortality_causes where organization_id = $1',
      [ids.orgA],
    );
    check(
      'personne ne supprime une cause, elle se desactive',
      !deleted.ok || deleted.rowCount === 0,
      'une mortalite deja declaree la mentionne : son historique doit rester lisible',
    );
  });

  // ===================================================================
  group('Le vocabulaire ne franchit pas la frontiere');
  // ===================================================================

  await asUser(client, ids.bManager, async () => {
    const foreign = await client.query(
      `select count(*)::int as n from public.mortality_causes
       where organization_id = $1`,
      [ids.orgA],
    );
    expectEqual(
      "le responsable de B ne voit pas les causes de A",
      foreign.rows[0].n,
      0,
    );

    const intrusion = await attempt(
      client,
      `insert into public.mortality_causes (organization_id, label)
       values ($1, 'Injectee depuis B')`,
      [ids.orgA],
    );
    expectEqual(
      "il ne peut pas en ajouter chez A",
      intrusion.code,
      DENIED,
    );
  });

  await asAnon(client, async () => {
    const visible = await attempt(
      client,
      'select count(*) from public.mortality_causes',
    );
    check(
      "un visiteur ne voit aucune cause",
      !visible.ok || visible.rowCount === 0,
    );
  });
}
