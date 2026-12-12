// Le rail de reglement : une reference, un webhook signe, une periode qui
// s'etend (ADR-018, ADR-019).
//
// CE QUI EST VERIFIE ICI TIENT EN UNE PHRASE : rien de ce qu'un client
// envoie ne peut prolonger son abonnement. Ni un `insert` direct, ni un
// montant choisi, ni un evenement rejoue. Le seul chemin est
// `settle_subscription_payment`, reservee a `service_role`.

import { asUser, check, expectDenied, expectEqual, group } from './harness.mjs';
import { ids } from './fixtures.mjs';

const DENIED = '42501';

async function tenter(client, sql, params = []) {
  await client.query('savepoint essai');
  try {
    const result = await client.query(sql, params);
    await client.query('release savepoint essai');
    return { ok: true, value: result.rows[0] };
  } catch (error) {
    await client.query('rollback to savepoint essai');
    await client.query('release savepoint essai');
    return { ok: false, code: error.code, message: error.message };
  }
}

/// L'intention, telle que le responsable la demande.
const ouvrir = (client, fournisseur = 'orange_money', plan = 'standard') =>
  tenter(
    client,
    'select public.start_subscription_checkout($1, $2) as r',
    [plan, fournisseur],
  );

/// Le reglement, tel qu'un webhook signe l'appelle. Hors usurpation : la
/// fonction est reservee a `service_role`, et ces verifications portent sur
/// ce qu'elle FAIT, non sur qui peut l'appeler, teste separement.
const regler = (client, params) =>
  client.query(
    `select public.settle_subscription_payment(
              $1, $2, $3, $4, $5, $6, '{}'::jsonb) as r`,
    params,
  );

const abonnement = async (client) => {
  const { rows } = await client.query(
    `select status, current_period_end, cancel_at_period_end
     from public.subscriptions where organization_id = $1`,
    [ids.orgA],
  );
  return rows[0] ?? null;
};

export async function run(client) {
  // ===================================================================
  group('Demander a payer n ouvre aucun droit');
  // ===================================================================

  // POINT DE DEPART POSE, NON SUPPOSE. La suite du verrou d'abonnement
  // tourne avant celle-ci et laisse orgA dans un etat qui lui appartient,
  // parfois sans abonnement du tout. On repart d'une organisation
  // suspendue, le cas ou le rail sert vraiment.
  await client.query(
    `insert into public.subscriptions
       (organization_id, plan_id, status, current_period_start,
        current_period_end, provider)
     select $1, p.id, 'active', now() - interval '1 month',
            now() - interval '1 day', 'manual'
       from public.plans p where p.code = 'standard'
     on conflict (organization_id) do update
       set status = 'active',
           current_period_end = excluded.current_period_end,
           cancelled_at = null,
           cancel_at_period_end = false`,
    [ids.orgA],
  );

  const avant = await abonnement(client);

  // ===================================================================
  group('Un fournisseur non propose ne recoit aucune intention');
  // ===================================================================

  // L'ETAT DE PRODUCTION, VERIFIE AVANT D'ETRE CONTOURNE. Tant que le
  // paiement en ligne est suspendu, aucune reference ne part vers un
  // fournisseur dont les fonctions ne sont pas deployees.
  const suspendu = await asUser(client, ids.aManager, () => ouvrir(client));
  check(
    'le serveur refuse un fournisseur retire de l offre',
    !suspendu.ok && /moyen de paiement indisponible/.test(suspendu.message),
    suspendu.ok ? 'intention ouverte' : suspendu.message,
  );

  // La suite verifie le rail lui-meme : on le rouvre, dans la transaction
  // annulee, comme le fera le jour de la relance.
  await client.query(
    `update public.payment_providers
     set is_client_selectable = true, is_active = true
     where code in ('orange_money', 'paypal', 'stripe')`,
  );

  const intention = await asUser(client, ids.aManager, () => ouvrir(client));
  check('le responsable obtient une reference', intention.ok, intention.message ?? '');

  const reference = intention.value?.r?.reference;
  check(
    'la reference se dicte au telephone',
    /^WSN-[2-9A-HJ-NP-Z]{6}$/.test(reference ?? ''),
    reference ?? 'aucune',
  );

  const apresIntention = await abonnement(client);
  expectEqual(
    'l abonnement n a pas bouge',
    apresIntention.current_period_end.getTime(),
    avant.current_period_end.getTime(),
  );

  // LE MONTANT VIENT DE `plan_prices`, PAS DE L'APPELANT. Il n'y a
  // volontairement aucun parametre de montant dans la signature : c'est ce
  // qui rend impossible de payer un franc pour un mois.
  expectEqual('le montant est celui du plan', Number(intention.value.r.amount), 150000);
  expectEqual('la devise aussi', intention.value.r.currency.trim(), 'GNF');

  // ===================================================================
  group('Un appui repete rend la meme reference');
  // ===================================================================

  const seconde = await asUser(client, ids.aManager, () => ouvrir(client));
  expectEqual(
    'deux appuis, une seule reference',
    seconde.value.r.reference,
    reference,
  );
  check('et la reprise se dit', seconde.value.r.reused === true, '');

  const { rows: combien } = await client.query(
    `select count(*)::int as n from public.subscription_payments
     where organization_id = $1 and status = 'pending'`,
    [ids.orgA],
  );
  expectEqual('une seule intention ouverte', combien[0].n, 1);

  // ===================================================================
  group('Le role decide, et le montant ne se propose pas');
  // ===================================================================

  for (const [nom, utilisateur] of [
    ['le gestionnaire', ids.aOperator],
    ['l agent', ids.aOperator2],
  ]) {
    const essai = await asUser(client, utilisateur, () => ouvrir(client));
    check(
      `${nom} ne peut pas ouvrir de reglement`,
      !essai.ok && essai.code === DENIED,
      essai.code ?? 'accepte',
    );
  }

  // LA TABLE N'A AUCUNE POLICY D'ECRITURE. Un responsable qui inscrirait
  // son propre paiement a 1 GNF n'est refuse par aucune condition : il
  // l'est parce qu'il n'existe rien pour l'autoriser.
  const ecriture = await asUser(client, ids.aManager, () =>
    expectDenied(
      client,
      `insert into public.subscription_payments
         (organization_id, plan_id, provider, reference, amount, currency,
          billing_interval, expires_at)
       select $1, p.id, 'manual', 'WSN-ZZZZZZ', 1, 'GNF', 'month',
              now() + interval '1 day'
       from public.plans p where p.code = 'standard'`,
      [ids.orgA],
    ),
  );
  expectEqual('personne n inscrit son propre paiement', ecriture, DENIED);

  const modification = await asUser(client, ids.aManager, () =>
    expectDenied(
      client,
      `update public.subscription_payments set status = 'succeeded'
       where organization_id = $1`,
      [ids.orgA],
    ),
  );
  check(
    'et personne ne declare le sien regle',
    modification === DENIED || modification === null,
    modification ?? 'accepte',
  );

  const { rows: intact } = await client.query(
    `select count(*)::int as n from public.subscription_payments
     where organization_id = $1 and status = 'succeeded'`,
    [ids.orgA],
  );
  expectEqual('aucun reglement n a ete declare', intact[0].n, 0);

  // ===================================================================
  group('Un fournisseur qui ne regle pas la devise du plan est refuse');
  // ===================================================================

  // L'OFFRE A DEUX PRIX, PARCE QU'ELLE A DEUX PUBLICS : 150 000 GNF chez
  // Orange Money, 22 EUR HT chez PayPal et Stripe, le proprietaire d'une
  // ferme guineenne vit souvent en Europe. La devise n'est jamais recue de
  // l'appelant : elle se deduit de ce que le fournisseur debite.
  const paypalOuvert = await asUser(client, ids.aManager, () =>
    ouvrir(client, 'paypal'),
  );
  check('PayPal ouvre un reglement', paypalOuvert.ok, paypalOuvert.message ?? '');
  expectEqual(
    'la devise est deduite, jamais recue',
    paypalOuvert.value.r.currency.trim(),
    'EUR',
  );
  expectEqual(
    'et le prix est celui de sa devise',
    Number(paypalOuvert.value.r.amount),
    22,
  );

  const referencePaypal = paypalOuvert.value.r.reference;

  // SANS TARIF DANS SA DEVISE, LE REFUS TOMBE A LA CREATION DE
  // L'INTENTION, avec un message qui le dit, et non a la page du
  // fournisseur, ou personne ne saurait pourquoi. On retire le tarif euro
  // le temps de l'eprouver, puisque c'est l'etat qu'a connu le produit
  // avant qu'un prix europeen soit publie.
  await client.query('savepoint sans_euro');
  await client.query(
    `update public.plan_prices set is_active = false
     where currency = 'EUR'`,
  );

  const paypalSansTarif = await asUser(client, ids.aManager, () =>
    ouvrir(client, 'paypal', 'standard'),
  );
  check(
    'un fournisseur sans tarif dans sa devise est refuse',
    !paypalSansTarif.ok && paypalSansTarif.code === '22023',
    paypalSansTarif.code ?? 'accepte',
  );
  check(
    'et le message dit lequel',
    (paypalSansTarif.message ?? '').includes('PayPal'),
    paypalSansTarif.message ?? '',
  );

  await client.query('rollback to savepoint sans_euro');
  await client.query('release savepoint sans_euro');

  // ===================================================================
  group('Un reglement etend la periode, et une seule fois');
  // ===================================================================

  const regle = await regler(client, [
    'orange_money',
    'evt-orange-1',
    reference,
    'txn-1',
    150000,
    'GNF',
  ]);
  check('le reglement est applique', regle.rows[0].r.applied === true, '');

  const apresReglement = await abonnement(client);
  check(
    'la periode repart de maintenant',
    apresReglement.current_period_end > new Date(),
    `${apresReglement.current_period_end}`,
  );
  expectEqual('et l abonnement redevient actif', apresReglement.status, 'active');

  // IDEMPOTENCE. Le meme evenement rejoue ne prolonge rien, et ne leve pas
  // d'erreur : un webhook qui echoue est rejoue indefiniment.
  const rejeu = await regler(client, [
    'orange_money',
    'evt-orange-1',
    reference,
    'txn-1',
    150000,
    'GNF',
  ]);
  expectEqual('un rejeu ne prolonge rien', rejeu.rows[0].r.applied, false);
  expectEqual('et il le dit', rejeu.rows[0].r.reason, 'already_applied');

  const apresRejeu = await abonnement(client);
  expectEqual(
    'la periode est inchangee',
    apresRejeu.current_period_end.getTime(),
    apresReglement.current_period_end.getTime(),
  );

  // UN AUTRE EVENEMENT SUR LE MEME PAIEMENT NON PLUS. Un fournisseur qui
  // emet deux types pour un seul encaissement ne doit pas donner deux mois.
  const autreEvenement = await regler(client, [
    'orange_money',
    'evt-orange-2',
    reference,
    'txn-1',
    150000,
    'GNF',
  ]);
  expectEqual(
    'un second evenement sur le meme paiement non plus',
    autreEvenement.rows[0].r.reason,
    'already_settled',
  );

  // ===================================================================
  group('Ce qui arrive de travers ne prolonge rien');
  // ===================================================================

  const inconnue = await regler(client, [
    'orange_money',
    'evt-orange-9',
    'WSN-ZZZZZZ',
    'txn-9',
    150000,
    'GNF',
  ]);
  expectEqual(
    'une reference inconnue ne leve pas d erreur',
    inconnue.rows[0].r.reason,
    'unknown_reference',
  );

  // Une nouvelle intention, pour eprouver le montant.
  await client.query(
    `update public.subscriptions
     set current_period_end = now() - interval '1 day'
     where organization_id = $1`,
    [ids.orgA],
  );
  const partielle = await asUser(client, ids.aManager, () => ouvrir(client));
  const refPartielle = partielle.value.r.reference;
  const avantPartiel = await abonnement(client);

  const insuffisant = await regler(client, [
    'orange_money',
    'evt-orange-3',
    refPartielle,
    'txn-3',
    50000,
    'GNF',
  ]);
  expectEqual(
    'un versement partiel ne rouvre pas la saisie',
    insuffisant.rows[0].r.reason,
    'amount_insufficient',
  );

  const apresPartiel = await abonnement(client);
  expectEqual(
    'la periode reste echue',
    apresPartiel.current_period_end.getTime(),
    avantPartiel.current_period_end.getTime(),
  );

  const { rows: trace } = await client.query(
    `select event_type from public.subscription_events
     where provider_event_id = 'evt-orange-3'`,
  );
  expectEqual('mais l argent arrive laisse une trace', trace[0]?.event_type, 'payment_failed');

  // LA DEVISE AUSSI EST VERIFIEE. Cinquante mille francs guineens et
  // cinquante mille euros ne sont pas le meme paiement.
  const mauvaiseDevise = await regler(client, [
    'orange_money',
    'evt-orange-4',
    refPartielle,
    'txn-4',
    150000,
    'EUR',
  ]);
  expectEqual(
    'une devise differente est refusee',
    mauvaiseDevise.rows[0].r.reason,
    'currency_mismatch',
  );

  // UN MONTANT SUPERIEUR PASSE. On ne refuse pas de l'argent deja encaisse
  // par l'operateur : le refuser laisserait le client suspendu avec sa
  // transaction aboutie.
  const genereux = await asUser(client, ids.aManager, () => ouvrir(client));
  const genereuse = await regler(client, [
    'orange_money',
    'evt-orange-5',
    genereux.value.r.reference,
    'txn-5',
    200000,
    'GNF',
  ]);
  expectEqual('un trop-percu est accepte', genereuse.rows[0].r.applied, true);

  // ===================================================================
  group('Payer en avance ne perd pas les jours restants');
  // ===================================================================

  const avantAvance = await abonnement(client);
  const avance = await asUser(client, ids.aManager, () => ouvrir(client));

  await regler(client, [
    'orange_money',
    'evt-orange-6',
    avance.value.r.reference,
    'txn-6',
    150000,
    'GNF',
  ]);

  const apresAvance = await abonnement(client);
  const gagne =
    (apresAvance.current_period_end - avantAvance.current_period_end) /
    (24 * 3600 * 1000);
  check(
    'un mois s ajoute au terme, pas a aujourd hui',
    gagne >= 27 && gagne <= 32,
    `${Math.round(gagne)} jours`,
  );

  // ===================================================================
  group('Un remboursement integral ferme la periode');
  // ===================================================================

  const { rows: dernier } = await client.query(
    `select reference, amount from public.subscription_payments
     where organization_id = $1 and status = 'succeeded'
     order by settled_at desc limit 1`,
    [ids.orgA],
  );

  const rembourse = await client.query(
    `select public.refund_subscription_payment(
              'orange_money', 'evt-orange-7', $1, $2, '{}'::jsonb) as r`,
    [dernier[0].reference, dernier[0].amount],
  );
  expectEqual('le remboursement est consigne', rembourse.rows[0].r.applied, true);
  expectEqual('et il est integral', rembourse.rows[0].r.full_refund, true);

  const apresRemboursement = await abonnement(client);
  check(
    'la periode est ramenee a maintenant',
    apresRemboursement.current_period_end <= new Date(),
    `${apresRemboursement.current_period_end}`,
  );

  // ===================================================================
  group('Les fonctions de reglement sont hors de portee du client');
  // ===================================================================

  // C'EST LE DROIT D'EXECUTION QUI REFUSE, pas une condition dans le
  // corps. Un client authentifie n'atteint jamais la premiere ligne.
  for (const appel of [
    `select public.settle_subscription_payment(
              'orange_money', 'x', 'WSN-AAAAAA', null, 1, 'GNF', '{}'::jsonb)`,
    `select public.fail_subscription_payment(
              'orange_money', 'x', 'WSN-AAAAAA', 'failed', null, '{}'::jsonb)`,
    `select public.refund_subscription_payment(
              'orange_money', 'x', 'WSN-AAAAAA', 1, '{}'::jsonb)`,
    `select public.attach_provider_checkout('WSN-AAAAAA', 'x', 'https://x')`,
    'select public.expire_stale_checkouts()',
  ]) {
    const nom = appel.match(/public\.(\w+)/)[1];
    const refus = await asUser(client, ids.aManager, () =>
      expectDenied(client, appel),
    );
    expectEqual(`${nom} est refusee a un client`, refus, DENIED);
  }

  // ===================================================================
  group('Chacun ne voit que ses propres reglements');
  // ===================================================================

  const vuManagerB = await asUser(client, ids.bManager, async () => {
    const { rows } = await client.query(
      `select count(*)::int as n from public.subscription_payments
       where organization_id = $1`,
      [ids.orgA],
    );
    return rows[0].n;
  });
  expectEqual('le responsable de B ne voit rien de A', vuManagerB, 0);

  // LE GESTIONNAIRE LIT L'ABONNEMENT, PAS LES REGLEMENTS. Il tient les
  // comptes de la ferme ; la reference avec laquelle on paie l'organisation
  // ne le regarde pas.
  const vuOperateur = await asUser(client, ids.aOperator, async () => {
    const { rows } = await client.query(
      'select count(*)::int as n from public.subscription_payments',
    );
    return rows[0].n;
  });
  expectEqual('le gestionnaire ne voit aucun reglement', vuOperateur, 0);

  // ===================================================================
  group('Abandonner, et ne pas renouveler');
  // ===================================================================

  const aAbandonner = await asUser(client, ids.aManager, () => ouvrir(client));
  const refAbandon = aAbandonner.value.r.reference;

  const abandonAgent = await asUser(client, ids.aOperator2, () =>
    tenter(client, 'select public.cancel_subscription_checkout($1)', [refAbandon]),
  );
  check(
    'un agent n abandonne pas la reference du responsable',
    !abandonAgent.ok && abandonAgent.code === DENIED,
    abandonAgent.code ?? 'accepte',
  );

  const abandon = await asUser(client, ids.aManager, () =>
    tenter(client, 'select public.cancel_subscription_checkout($1)', [refAbandon]),
  );
  check('le responsable abandonne la sienne', abandon.ok, abandon.message ?? '');

  // UN REGLEMENT ABOUTI NE S'ANNULE PAS : c'est un remboursement.
  const abandonRegle = await asUser(client, ids.aManager, () =>
    tenter(client, 'select public.cancel_subscription_checkout($1)', [
      dernier[0].reference,
    ]),
  );
  check(
    'un reglement abouti ne s annule pas',
    !abandonRegle.ok,
    abandonRegle.code ?? 'accepte',
  );

  // La resiliation demandee par le client NE COUPE RIEN.
  const avantResiliation = await abonnement(client);
  await asUser(client, ids.aManager, () =>
    client.query('select public.request_subscription_cancellation(true)'),
  );
  const apresResiliation = await abonnement(client);

  expectEqual(
    'le non-renouvellement est enregistre',
    apresResiliation.cancel_at_period_end,
    true,
  );
  expectEqual(
    'et la periode n est pas touchee',
    apresResiliation.current_period_end.getTime(),
    avantResiliation.current_period_end.getTime(),
  );

  // PAYER APRES AVOIR RESILIE EST UN RENOUVELLEMENT. Laisser le drapeau
  // leve resilierait un abonnement qui vient d'etre paye.
  const apresCoup = await asUser(client, ids.aManager, () => ouvrir(client));
  await regler(client, [
    'orange_money',
    'evt-orange-8',
    apresCoup.value.r.reference,
    'txn-8',
    150000,
    'GNF',
  ]);
  const apresPaiementTardif = await abonnement(client);
  expectEqual(
    'payer leve le drapeau de resiliation',
    apresPaiementTardif.cancel_at_period_end,
    false,
  );

  // ===================================================================
  group('Approuve n est pas encaisse');
  // ===================================================================

  // LA SEQUENCE QUE PAYPAL IMPOSE, ET QU AUCUN AUTRE N IMPOSAIT : l ordre
  // approuve arrive d abord, la capture ensuite. Deux evenements pour un
  // seul paiement.
  //
  // Le premier ne doit rien prolonger, un acheteur qui approuve puis
  // abandonne obtiendrait un mois gratuit, et le second doit prolonger
  // MALGRE le premier : c est la que se joue le passage par `processing`,
  // un statut que le rail ne traversait pas avant PayPal.
  const enDeuxTemps = await asUser(client, ids.aManager, () => ouvrir(client));
  const refDeuxTemps = enDeuxTemps.value.r.reference;
  const avantApprobation = await abonnement(client);

  const approuve = await client.query(
    `select public.fail_subscription_payment(
              'orange_money', 'evt-approuve-1', $1, 'processing',
              'ordre approuve', '{}'::jsonb) as r`,
    [refDeuxTemps],
  );
  expectEqual('l approbation est consignee', approuve.rows[0].r.applied, true);

  const apresApprobation = await abonnement(client);
  expectEqual(
    'et elle ne prolonge rien',
    apresApprobation.current_period_end.getTime(),
    avantApprobation.current_period_end.getTime(),
  );

  const capture = await regler(client, [
    'orange_money',
    'evt-capture-1',
    refDeuxTemps,
    'txn-capture-1',
    150000,
    'GNF',
  ]);
  expectEqual('la capture, elle, regle', capture.rows[0].r.applied, true);

  const apresCapture = await abonnement(client);
  check(
    'un paiement passe par processing prolonge quand meme',
    apresCapture.current_period_end > apresApprobation.current_period_end,
    `${apresCapture.current_period_end}`,
  );

  const { rows: apresDeuxTemps } = await client.query(
    'select status from public.subscription_payments where reference = $1',
    [refDeuxTemps],
  );
  expectEqual(
    'et le paiement finit reussi',
    apresDeuxTemps[0].status,
    'succeeded',
  );

  // ===================================================================
  group('La reference perimee ne bloque pas la suivante');
  // ===================================================================

  await client.query(
    `update public.subscription_payments
     set expires_at = now() - interval '1 hour'
     where reference = $1`,
    [referencePaypal],
  );

  const perimees = await client.query(
    'select public.expire_stale_checkouts() as n',
  );
  check(
    'les intentions perimees sont fermees',
    perimees.rows[0].n >= 1,
    `${perimees.rows[0].n}`,
  );

  const apresPeremption = await asUser(client, ids.aManager, () =>
    ouvrir(client, 'paypal'),
  );
  check(
    'et une nouvelle reference peut etre tiree',
    apresPeremption.ok && apresPeremption.value.r.reference !== referencePaypal,
    apresPeremption.value?.r?.reference ?? apresPeremption.message ?? '',
  );
}
