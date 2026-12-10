// Saisir par WhatsApp (ADR-052).
//
// La fonction Edge endosse l'identité du membre exactement comme `asUser` :
// ce qu'elle peut écrire se prouve donc ici, par les mêmes policies.

import { readFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

import { asUser, check, expectEqual, group } from './harness.mjs';
import { ids } from './fixtures.mjs';

const WEBHOOK = join(
  dirname(fileURLToPath(import.meta.url)),
  '..', 'functions', 'whatsapp-webhook', 'index.ts',
);

async function essai(client, sql, params = []) {
  await client.query('savepoint whatsapp');
  try {
    const result = await client.query(sql, params);
    await client.query('release savepoint whatsapp');
    return { ok: true, count: result.rowCount, rows: result.rows };
  } catch (error) {
    await client.query('rollback to savepoint whatsapp');
    await client.query('release savepoint whatsapp');
    return { ok: false, count: 0, code: error.code, message: error.message };
  }
}

async function puisAnnuler(client, fn) {
  await client.query('savepoint parenthese');
  try {
    return await fn();
  } finally {
    await client.query('rollback to savepoint parenthese');
    await client.query('release savepoint parenthese');
  }
}

/** Comme la fonction Edge avec la clé serveur. */
async function asService(client, fn) {
  await client.query('savepoint service');
  try {
    await client.query('set local role service_role');
    return await fn();
  } finally {
    await client.query('reset role');
    await client.query('release savepoint service');
  }
}

const PHONE = '+224622123456';

const demanderCode = (client, userId) =>
  asUser(client, userId, () =>
    essai(client, 'select * from public.create_whatsapp_link_code()'),
  );

const relier = (client, phone, code) =>
  asService(client, () =>
    essai(client, 'select public.whatsapp_link($1, $2) as user_id', [phone, code]),
  );

export async function run(client) {
  // ===================================================================
  group('WhatsApp : relier un numéro');
  // ===================================================================

  await puisAnnuler(client, async () => {
    const demande = await demanderCode(client, ids.aOperator);
    check('un membre actif obtient un code', demande.ok, demande.message);
    const code = demande.rows?.[0]?.code ?? '';
    check('le code fait huit caractères sans ambiguïté', /^[A-Z2-9]{8}$/.test(code), code);

    const lien = await relier(client, PHONE, code.toLowerCase());
    expectEqual('le code renvoyé relie le numéro au membre', lien.rows?.[0]?.user_id, ids.aOperator);

    const rejeu = await relier(client, '+224622999999', code);
    expectEqual('un code ne sert qu’une fois', rejeu.rows?.[0]?.user_id, null);

    const qui = await asService(client, () =>
      essai(client, 'select public.whatsapp_member($1) as user_id', [PHONE]),
    );
    expectEqual('le numéro désigne le membre', qui.rows?.[0]?.user_id, ids.aOperator);
  });

  await puisAnnuler(client, async () => {
    const expire = await demanderCode(client, ids.aOperator);
    await client.query(
      `update public.whatsapp_link_codes set expires_at = now() - interval '1 minute'
       where code = $1`,
      [expire.rows[0].code],
    );
    const r = await relier(client, PHONE, expire.rows[0].code);
    expectEqual('un code expiré ne relie rien', r.rows?.[0]?.user_id, null);
  });

  await puisAnnuler(client, async () => {
    const suspendu = await demanderCode(client, ids.aSuspended);
    expectEqual('un membre suspendu n’obtient pas de code', suspendu.code, '42501');

    for (let i = 0; i < 5; i++) await relier(client, PHONE, 'ZZZZZZZZ');
    const bon = await demanderCode(client, ids.aOperator);
    const bloque = await relier(client, PHONE, bon.rows[0].code);
    expectEqual('cinq échecs en une heure bloquent le numéro', bloque.rows?.[0]?.user_id, null);
  });

  await puisAnnuler(client, async () => {
    const a = await demanderCode(client, ids.aOperator);
    await relier(client, PHONE, a.rows[0].code);
    const b = await demanderCode(client, ids.aOperator2);
    await relier(client, PHONE, b.rows[0].code);

    const { rows } = await client.query(
      'select user_id from public.whatsapp_links where phone = $1',
      [PHONE],
    );
    expectEqual('un numéro ne se relie qu’à un membre', rows.length, 1);
    expectEqual('le dernier prouvé l’emporte', rows[0]?.user_id, ids.aOperator2);

    await client.query(
      `update public.organization_members set status = 'suspended'
       where user_id = $1`,
      [ids.aOperator2],
    );
    const qui = await asService(client, () =>
      essai(client, 'select public.whatsapp_member($1) as user_id', [PHONE]),
    );
    expectEqual('un membre suspendu n’est plus personne, même relié', qui.rows?.[0]?.user_id, null);
  });

  // ===================================================================
  group('WhatsApp : qui voit et qui délie');
  // ===================================================================

  await puisAnnuler(client, async () => {
    const a = await demanderCode(client, ids.aOperator);
    await relier(client, PHONE, a.rows[0].code);

    const lui = await asUser(client, ids.aOperator, () =>
      essai(client, 'select 1 from public.whatsapp_links'),
    );
    expectEqual('le membre voit son numéro', lui.count, 1);

    const collegue = await asUser(client, ids.aOperator2, () =>
      essai(client, 'select 1 from public.whatsapp_links'),
    );
    expectEqual('un autre gestionnaire ne le voit pas', collegue.count, 0);

    const responsable = await asUser(client, ids.aManager, () =>
      essai(client, 'select 1 from public.whatsapp_links'),
    );
    expectEqual('le responsable le voit', responsable.count, 1);

    const etranger = await asUser(client, ids.bManager, () =>
      essai(client, 'select 1 from public.whatsapp_links'),
    );
    expectEqual('une autre organisation ne le voit pas', etranger.count, 0);

    const insertion = await asUser(client, ids.aOperator, () =>
      essai(
        client,
        `insert into public.whatsapp_links (organization_id, user_id, phone)
         values ($1, $2, '+224622000777')`,
        [ids.orgA, ids.aOperator],
      ),
    );
    expectEqual('personne ne relie sans code', insertion.code, '42501');

    const delie = await asUser(client, ids.aManager, () =>
      essai(client, 'delete from public.whatsapp_links where user_id = $1', [ids.aOperator]),
    );
    expectEqual('le responsable délie le numéro d’un membre', delie.count, 1);
  });

  await puisAnnuler(client, async () => {
    for (const [table, sql] of [
      ['codes', 'select 1 from public.whatsapp_link_codes'],
      ['conversations', 'select 1 from public.whatsapp_conversations'],
      ['messages traités', 'select 1 from public.whatsapp_inbound'],
    ]) {
      const r = await asUser(client, ids.aManager, () => essai(client, sql));
      expectEqual(`les ${table} sont fermés au client`, r.code, '42501');
    }

    const fonction = await asUser(client, ids.aManager, () =>
      essai(client, `select public.whatsapp_member('+224622123456')`),
    );
    expectEqual('le client n’interroge pas un numéro', fonction.code, '42501');
  });

  // ===================================================================
  group('WhatsApp : un message ne se traite qu’une fois');
  // ===================================================================

  await puisAnnuler(client, async () => {
    const premier = await asService(client, () =>
      essai(client, `select public.whatsapp_claim_message('wamid.TEST1') as neuf`),
    );
    const second = await asService(client, () =>
      essai(client, `select public.whatsapp_claim_message('wamid.TEST1') as neuf`),
    );
    expectEqual('le premier passage est neuf', premier.rows?.[0]?.neuf, true);
    expectEqual('le rejeu de Meta est ignoré', second.rows?.[0]?.neuf, false);
  });

  // ===================================================================
  group('WhatsApp : la collecte passe par les mêmes portes');
  // ===================================================================

  // Ce que fera la fonction Edge après « Confirmer » : endosser le membre
  // et insérer, avec l'identifiant de la conversation pour operation_id.
  await puisAnnuler(client, async () => {
    const nouvelleOperation = async () =>
      (await client.query('select gen_random_uuid() as op')).rows[0].op;
    const collecte = (userId, farmId, op, jour) =>
      asUser(client, userId, () =>
        essai(
          client,
          `insert into public.egg_collections
             (organization_id, farm_id, collection_date, trays, units, broken, operation_id)
           values ($1, $2, $4::date, 28, 15, 3, $3)
           on conflict (organization_id, operation_id) do nothing`,
          [ids.orgA, farmId, op, jour],
        ),
      );

    const op = await nouvelleOperation();
    const ok = await collecte(ids.aOperator, ids.farmA1, op, '2026-11-28');
    check('le gestionnaire au bloc Collecte saisit sa ferme', ok.ok && ok.count === 1, ok.message);

    const rejeu = await collecte(ids.aOperator, ids.farmA1, op, '2026-11-28');
    check('le même Confirmer rejoué n’écrit rien de plus', rejeu.ok && rejeu.count === 0, rejeu.message);

    const autreFerme = await collecte(ids.aOperator, ids.farmA2, await nouvelleOperation(), '2026-11-27');
    expectEqual('une ferme hors de son périmètre est refusée', autreFerme.code, '42501');

    const responsable = await collecte(ids.aManager, ids.farmA1, await nouvelleOperation(), '2026-11-26');
    expectEqual('le responsable ne saisit pas la collecte', responsable.code, '42501');
  });

  // ===================================================================
  group('WhatsApp : mortalité et sortie d’aliment passent par les mêmes portes');
  // ===================================================================

  await puisAnnuler(client, async () => {
    const op = async () => (await client.query('select gen_random_uuid() as op')).rows[0].op;
    // Mêmes insertions que `record` dans whatsapp-webhook/index.ts.
    const mortalite = (userId, farmId, operation, quantite, cause) =>
      asUser(client, userId, () =>
        essai(
          client,
          `insert into public.livestock_events
             (organization_id, farm_id, category, event_type, quantity,
              occurred_on, is_initial, operation_id, notes)
           values ($1, $2, 'layer'::public.livestock_category, 'mortality', $4,
                   date '2026-11-28', false, $3, $5)
           on conflict (organization_id, operation_id) do nothing`,
          [ids.orgA, farmId, operation, quantite, cause],
        ),
      );
    const sortie = (userId, operation, quantite) =>
      asUser(client, userId, () =>
        essai(
          client,
          `insert into public.inventory_movements
             (organization_id, farm_id, item_id, movement_type, quantity,
              occurred_on, destination, operation_id)
           values ($1, $2, $3, 'consumption', $5, date '2026-11-28', 'layer', $4)
           on conflict (organization_id, operation_id) do nothing`,
          [ids.orgA, ids.farmA1, ids.itemA1, operation, quantite],
        ),
      );

    const m = await op();
    const morts = await mortalite(ids.aOperator, ids.farmA1, m, 4, 'Maladie');
    check('le gestionnaire au bloc Collecte déclare une mortalité', morts.ok && morts.count === 1, morts.message);
    const rejeu = await mortalite(ids.aOperator, ids.farmA1, m, 4, 'Maladie');
    check('le même Confirmer rejoué n’écrit rien de plus', rejeu.ok && rejeu.count === 0, rejeu.message);
    expectEqual(
      'une mortalité hors de son périmètre est refusée',
      (await mortalite(ids.aOperator, ids.farmA2, await op(), 1, null)).code,
      '42501',
    );
    expectEqual(
      'le responsable ne la déclare pas par cette voie',
      (await mortalite(ids.aManager, ids.farmA1, await op(), 1, null)).code,
      '42501',
    );
    const s = await op();
    const ok = await sortie(ids.aOperator, s, 40);
    check('le gestionnaire au bloc Stocks sort de l’aliment', ok.ok && ok.count === 1, ok.message);
    const rejeuSortie = await sortie(ids.aOperator, s, 40);
    check('la même sortie rejouée n’écrit rien de plus', rejeuSortie.ok && rejeuSortie.count === 0, rejeuSortie.message);
    const trop = await sortie(ids.aOperator, await op(), 100000);
    check(
      'une sortie au-delà du stock est refusée, avec un message lisible',
      !trop.ok && !trop.message.includes('"') && !/violates|permission denied/i.test(trop.message),
      trop.message,
    );

    await client.query(
      `update public.organization_members set duties = array['collection']::public.member_duty[]
        where user_id = $1 and organization_id = $2`,
      [ids.aOperator, ids.orgA],
    );
    expectEqual(
      'sans le bloc Stocks, la sortie est refusée',
      (await sortie(ids.aOperator, await op(), 1)).code,
      '42501',
    );
  });

  // Mêmes lectures que `contextOf` : causes et aliments, sous la RLS.
  await puisAnnuler(client, async () => {
    await client.query(
      `insert into public.mortality_causes (organization_id, label, position)
       values ($1, 'Zz rare', 0), ($1, 'Zz courante', 99)
       on conflict (organization_id, label) do nothing`,
      [ids.orgA],
    );
    for (let i = 0; i < 3; i++) {
      await client.query(
        `insert into public.livestock_events
           (organization_id, farm_id, category, event_type, quantity, occurred_on, is_initial, operation_id, notes)
         values ($1, $2, 'layer', 'mortality', 1, date '2026-11-20', false, gen_random_uuid(), 'Zz courante')`,
        [ids.orgA, ids.farmA1],
      );
    }
    const causes = await asUser(client, ids.aOperator, () =>
      essai(
        client,
        `select c.label
           from public.mortality_causes c
           left join lateral (
             select count(*) as n from public.livestock_events e
              where e.organization_id = c.organization_id
                and e.event_type = 'mortality'
                and e.notes = c.label
                and e.occurred_on > $2::date - 365
           ) u on true
          where c.organization_id = $1 and c.is_active
          order by u.n desc, c.position, c.label`,
        [ids.orgA, '2026-11-28'],
      ),
    );
    check('le gestionnaire lit les causes', causes.ok, causes.message);
    const labels = causes.rows?.map((r) => r.label) ?? [];
    check(
      'la cause la plus déclarée passe devant, quelle que soit sa position',
      labels.indexOf('Zz courante') === 0 && labels.includes('Zz rare'),
      labels.join(', '),
    );

    const aliments = await asUser(client, ids.aOperator, () =>
      essai(
        client,
        `select i.id::text as id, i.farm_id::text as farm_id, i.name, i.unit,
                coalesce(l.current_quantity, 0)::float8 as available,
                coalesce(i.livestock_category::text, 'shared') as destination
           from public.inventory_items i
           left join public.inventory_levels l on l.item_id = i.id
           left join lateral (
             select count(*) as n from public.inventory_movements mv
              where mv.item_id = i.id
                and mv.movement_type = 'consumption'
                and mv.occurred_on > $2::date - 90
           ) u on true
          where i.organization_id = $1
            and i.is_active and i.category = 'feed'
          order by u.n desc, i.name`,
        [ids.orgA, '2026-11-28'],
      ),
    );
    check('le gestionnaire lit les aliments et leur stock', aliments.ok, aliments.message);
    check(
      'la RLS ne lui montre que les aliments de sa ferme',
      (aliments.rows ?? []).length > 0 && aliments.rows.every((r) => r.farm_id === ids.farmA1),
      JSON.stringify(aliments.rows),
    );
    const ponte = aliments.rows?.find((r) => r.id === ids.itemA1);
    check('le stock de l’aliment est lu', ponte !== undefined && ponte.available > 0, JSON.stringify(ponte));
    expectEqual('la destination vient de l’article', ponte?.destination, 'layer');
  });

  // ===================================================================
  group('WhatsApp : le contexte se lit avec les droits du membre');
  // ===================================================================

  // La fonction Edge lit rôle, blocs et fermes en endossant le membre. Le
  // 2026-12-09, elle appelait une fonction `app` que `authenticated` ne peut
  // pas exécuter : chaque message après la liaison échouait en silence.

  // Même requête que `contextOf` dans whatsapp-webhook/index.ts.
  const fermes = await asUser(client, ids.aOperator, () =>
    essai(
      client,
      `select f.id::text as id, f.name,
              public.farm_population_at(f.id, $2::date, 'layer') as layers,
              public.farm_population_at(f.id, $2::date, 'chick') as chicks
         from public.farms f
        where f.is_active and f.organization_id = $1
        order by f.name`,
      [ids.orgA, '2026-11-28'],
    ),
  );
  check('le gestionnaire lit les fermes de son contexte', fermes.ok, fermes.message);
  expectEqual(
    'la RLS ne lui montre que sa ferme',
    fermes.rows?.map((f) => f.id).join(','),
    ids.farmA1,
  );
  check(
    'il lit l’effectif du jour, qui plafonne la mortalité déclarée',
    fermes.rows?.[0]?.layers > 0,
    JSON.stringify(fermes.rows?.[0]),
  );

  const source = readFileSync(WEBHOOK, 'utf8').replace(/\/\/.*$/gm, '');
  const appelees = [...new Set([...source.matchAll(/\bapp\.(\w+)\s*\(/g)].map((m) => m[1]))];
  for (const nom of appelees) {
    const droit = await essai(
      client,
      `select bool_or(has_function_privilege('authenticated', p.oid, 'execute')) as permis
         from pg_proc p join pg_namespace n on n.oid = p.pronamespace
        where n.nspname = 'app' and p.proname = $1`,
      [nom],
    );
    expectEqual(`le webhook peut appeler app.${nom} au nom du membre`, droit.rows?.[0]?.permis, true);
  }
}
