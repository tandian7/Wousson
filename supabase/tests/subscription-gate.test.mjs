// L'abonnement decide de l'ecriture, jamais de la lecture.
//
// TROIS PROPRIETES, ET LA PREMIERE EST LA PLUS IMPORTANTE : une
// organisation SANS abonnement ecrit normalement. Il y a aujourd'hui zero
// plan et zero abonnement en production ; gater sur « possede un
// abonnement actif » aurait fige la seule organisation existante le jour
// de la mise en service. On ne bloque que ce qui a ete vendu puis n'a pas
// ete paye.
//
// Les deux autres : un abonnement echu suspend la saisie, et la lecture
// n'est jamais touchee.

import { asUser, check, expectEqual, group } from './harness.mjs';
import { ids } from './fixtures.mjs';

const DENIED = '42501';

async function callOrCode(client, sql, params = []) {
  await client.query('savepoint gate');
  try {
    const result = await client.query(sql, params);
    await client.query('release savepoint gate');
    return { ok: true, value: result.rows[0] };
  } catch (error) {
    await client.query('rollback to savepoint gate');
    await client.query('release savepoint gate');
    return { ok: false, code: error.code, message: error.message };
  }
}

/// Une saisie ordinaire : la collecte du jour.
const saisir = (client, jour) =>
  callOrCode(
    client,
    `insert into public.egg_collections
       (organization_id, farm_id, collection_date, trays, units,
        operation_id)
     values ($1, $2, $3, 10, 0, gen_random_uuid())`,
    [ids.orgA, ids.farmA1, jour],
  );

/// Etat de l'abonnement, pose hors usurpation : la fonction publique est
/// reservee a la plateforme et ces tests portent sur le verrou, pas sur
/// elle.
const poser = (client, statut, joursAvantFin) =>
  client.query(
    `insert into public.subscriptions
       (organization_id, plan_id, status, current_period_start,
        current_period_end, cancelled_at, provider)
     select $1, p.id, $2::public.subscription_status,
            now() - interval '1 month',
            now() + ($3 || ' days')::interval,
            case when $2 = 'cancelled' then now() end,
            'manual'
       from public.plans p where p.code = 'standard'
     on conflict (organization_id) do update
       set status = excluded.status,
           current_period_end = excluded.current_period_end,
           cancelled_at = excluded.cancelled_at`,
    [ids.orgA, statut, String(joursAvantFin)],
  );

export async function run(client) {
  // ===================================================================
  group('Sans abonnement, rien ne change');
  // ===================================================================

  // Les fixtures posent un abonnement actif ; on l'efface pour observer le
  // cas qui compte vraiment, une organisation qui n'a jamais rien
  // souscrit, ce qui est l'etat de la seule organisation en production.
  await client.query(
    'delete from public.subscriptions where organization_id = $1',
    [ids.orgA],
  );

  const sansRien = await client.query(
    'select count(*)::int as n from public.subscriptions where organization_id = $1',
    [ids.orgA],
  );
  expectEqual('aucun abonnement', sansRien.rows[0].n, 0);

  const libre = await asUser(client, ids.aOperator2, () =>
    saisir(client, '2026-03-01'),
  );
  check(
    'la saisie passe malgre tout',
    libre.ok,
    `${libre.code} ${libre.message ?? ''}`,
  );

  // ===================================================================
  group('Un abonnement en cours ne gene pas');
  // ===================================================================

  await poser(client, 'active', 30);
  const enCours = await asUser(client, ids.aOperator2, () =>
    saisir(client, '2026-03-02'),
  );
  check('la saisie passe', enCours.ok, `${enCours.code}`);

  // Une periode d'essai est un abonnement en cours comme un autre.
  await poser(client, 'trialing', 7);
  const essai = await asUser(client, ids.aOperator2, () =>
    saisir(client, '2026-03-03'),
  );
  check('un essai en cours passe aussi', essai.ok, `${essai.code}`);

  // ===================================================================
  group('Un abonnement echu suspend la saisie');
  // ===================================================================

  const echeances = [
    // Periode depassee, meme avec un statut « actif » : c'est la date qui
    // decide, pas l'etiquette. Sans cela, un abonnement jamais mis a jour
    // par un webhook resterait ouvert indefiniment.
    ['une periode depassee', 'active', -1],
    ['un paiement en echec au-dela de la grace', 'past_due', -8],
    ['une resiliation', 'cancelled', 30],
    ['une expiration', 'expired', -1],
  ];

  for (const [libelle, statut, fin] of echeances) {
    await poser(client, statut, fin);
    const bloque = await asUser(client, ids.aOperator2, () =>
      saisir(client, '2026-03-10'),
    );
    check(
      `${libelle} suspend la saisie`,
      !bloque.ok && bloque.code === DENIED,
      bloque.code ?? 'accepte',
    );
    check(
      'et le message dit pourquoi',
      !bloque.ok && (bloque.message ?? '').includes('abonnement'),
      bloque.message ?? '',
    );
  }

  // ===================================================================
  group('La lecture n est jamais touchee');
  // ===================================================================

  // C'EST LE POINT QUI SEPARE « LECTURE SEULE » DE « ACCES COUPE ». Une
  // ferme impayee garde son cahier de comptes sous les yeux ; retenir ses
  // donnees se retourne contre le produit bien plus vite que ca ne fait
  // payer.
  await poser(client, 'expired', -1);

  await asUser(client, ids.aOperator2, async () => {
    const collectes = await client.query(
      'select count(*)::int as n from public.egg_collections where organization_id = $1',
      [ids.orgA],
    );
    check(
      'les collectes restent lisibles',
      collectes.rows[0].n > 0,
      `${collectes.rows[0].n}`,
    );
  });

  await asUser(client, ids.aOperator, async () => {
    const ventes = await client.query(
      'select count(*)::int as n from public.sales where organization_id = $1',
      [ids.orgA],
    );
    check(
      'les ventes restent lisibles',
      ventes.rows[0].n > 0,
      `${ventes.rows[0].n}`,
    );
  });

  // LE PROFIL RESTE MODIFIABLE : on corrige son nom meme impaye, et
  // l'equipe d'une organisation se gere pendant une suspension. Bloquer
  // cela serait une prise d otage de plus.
  await asUser(client, ids.aOperator2, async () => {
    const profil = await callOrCode(
      client,
      'update public.profiles set phone = $2 where id = $1',
      [ids.aOperator2, '620000000'],
    );
    check('son profil se modifie encore', profil.ok, `${profil.code}`);
  });

  // ===================================================================
  group("L equipe Wousson n ecrit pas non plus");
  // ===================================================================

  // CE TEST A CHANGE DE SENS EN COURS DE ROUTE, et c'est instructif : le
  // declencheur prevoyait une derogation pour la plateforme, « pour aider
  // un client a repartir ». Elle etait morte. L'ADR-004 lui refuse tout
  // acces RLS aux donnees d'exploitation, abonnement ou pas : la policy
  // refuse avant meme que la question de l'abonnement se pose.
  const cotePlateforme = await asUser(client, ids.platform, () =>
    callOrCode(
      client,
      `insert into public.egg_collections
         (organization_id, farm_id, collection_date, trays, units,
          operation_id)
       values ($1, $2, date '2026-03-20', 5, 0, gen_random_uuid())`,
      [ids.orgA, ids.farmA1],
    ),
  );
  check(
    'la frontiere de l ADR-004 tient, suspendu ou non',
    !cotePlateforme.ok && cotePlateforme.code === DENIED,
    cotePlateforme.code ?? 'accepte',
  );

  // ===================================================================
  group('Enregistrer un abonnement');
  // ===================================================================

  await client.query('delete from public.subscription_events where organization_id = $1', [ids.orgA]);
  await client.query('delete from public.subscriptions where organization_id = $1', [ids.orgA]);

  const parLaPlateforme = await asUser(client, ids.platform, () =>
    callOrCode(
      client,
      `select public.set_subscription(
                $1, 'standard', 'active',
                now() + interval '30 days') as v`,
      [ids.orgA],
    ),
  );
  check(
    'la plateforme enregistre un reglement',
    parLaPlateforme.ok,
    parLaPlateforme.code ?? '',
  );

  const trace = await client.query(
    `select event_type, provider, amount, currency
       from public.subscription_events where organization_id = $1`,
    [ids.orgA],
  );
  expectEqual('une trace est ecrite', trace.rowCount, 1);
  expectEqual('creation', trace.rows[0].event_type, 'created');
  expectEqual('reglement manuel', trace.rows[0].provider, 'manual');
  expectEqual(
    'au prix du plan',
    Number(trace.rows[0].amount),
    150000,
  );
  expectEqual('en francs guineens', trace.rows[0].currency.trim(), 'GNF');

  // UNE PROLONGATION N'EST PAS UNE CREATION, et la trace le distingue :
  // sans cela, on ne saurait pas depuis quand un client paie.
  await asUser(client, ids.platform, () =>
    client.query(
      `select public.set_subscription(
                $1, 'standard', 'active', now() + interval '60 days')`,
      [ids.orgA],
    ),
  );
  const deux = await client.query(
    `select event_type from public.subscription_events
      where organization_id = $1 order by created_at`,
    [ids.orgA],
  );
  expectEqual('deux traces', deux.rowCount, 2);
  expectEqual('la seconde est un renouvellement', deux.rows[1].event_type, 'renewed');

  // ===================================================================
  group('Un client ne prolonge pas son propre abonnement');
  // ===================================================================

  // Sans ce refus, personne n aurait de raison de payer.
  for (const [libelle, userId] of [
    ['un responsable', ids.aManager],
    ['un gestionnaire', ids.aOperator],
    ['un second gestionnaire', ids.aOperator2],
  ]) {
    const refuse = await asUser(client, userId, () =>
      callOrCode(
        client,
        `select public.set_subscription(
                  $1, 'standard', 'active', now() + interval '365 days')`,
        [ids.orgA],
      ),
    );
    check(
      `${libelle} ne peut pas s abonner lui-meme`,
      !refuse.ok && refuse.code === DENIED,
      refuse.code ?? 'accepte',
    );
  }

  const planInconnu = await asUser(client, ids.platform, () =>
    callOrCode(
      client,
      `select public.set_subscription(
                $1, 'plan-fantome', 'active', now() + interval '30 days')`,
      [ids.orgA],
    ),
  );
  check(
    'un plan inconnu est refuse',
    !planInconnu.ok && planInconnu.code === '22023',
    planInconnu.code ?? 'accepte',
  );

  // ===================================================================
  group('Les moyens de paiement');
  // ===================================================================

  // UNE LISTE, NON UN TYPE ENUMERE. Un moyen de paiement n'est pas une
  // categorie fermee comme un statut : Orange Money aujourd'hui, MTN ou
  // Wave demain selon les pays. Une contrainte de verification s'etend en
  // une ligne et se teste dans la transaction qui la pose ; un type
  // enumere interdit d'employer une valeur ajoutee avant de valider.
  for (const fournisseur of [
    'orange_money',
    'mtn_money',
    'wave',
    'mobile_money',
    'stripe',
    'bank_transfer',
    'manual',
  ]) {
    const essai = await asUser(client, ids.platform, () =>
      callOrCode(
        client,
        `select public.set_subscription(
                  $1, 'standard', 'active', now() + interval '30 days', $2)`,
        [ids.orgA, fournisseur],
      ),
    );
    check(`${fournisseur} est accepte`, essai.ok, essai.code ?? '');
  }

  // LA LISTE RESTE FERMEE. Sans contrainte, une faute de frappe
  // s'enregistrerait et le rapprochement des reglements sauterait cette
  // ligne sans rien dire.
  const inconnu = await asUser(client, ids.platform, () =>
    callOrCode(
      client,
      `select public.set_subscription(
                $1, 'standard', 'active', now() + interval '30 days',
                'bitcoin')`,
      [ids.orgA],
    ),
  );
  // `23503` ET NON `23514` DEPUIS L'ADR-019 : la liste etait une contrainte
  // de verification dupliquee sur deux tables, elle est devenue une cle
  // etrangere vers `payment_providers`. La propriete testee ne bouge pas,
  // la liste reste fermee, seul le mecanisme qui la ferme a change.
  check(
    'un fournisseur inconnu est refuse',
    !inconnu.ok && inconnu.code === '23503',
    inconnu.code ?? 'accepte',
  );

  // LE CLIENT ENCAISSE AUSSI SES PROPRES VENTES, et « mobile money » ne
  // disait pas lequel. Un exploitant qui rapproche ses comptes veut savoir
  // si l'argent est chez Orange ou chez MTN.
  const reglement = await callOrCode(
    client,
    `insert into public.payments
       (organization_id, sale_id, amount, currency, method, paid_on,
        operation_id)
     values ($1, $2, 1000, 'GNF', 'orange_money', current_date,
             gen_random_uuid())`,
    [ids.orgA, ids.saleA1],
  );
  check(
    'une vente se regle en Orange Money',
    reglement.ok,
    reglement.code ?? '',
  );

  // Remis a zero : les suites suivantes lisent ces fixtures.
  await client.query('delete from public.subscription_events where organization_id = $1', [ids.orgA]);
  await client.query('delete from public.subscriptions where organization_id = $1', [ids.orgA]);
}
