// Notifications.
//
// CE QUI EST VERIFIE ICI, dans l'ordre d'importance : qu'une alerte
// n'atteint que son destinataire, qu'un role ne recoit pas ce qui ne le
// regarde pas, et qu'une meme condition ne produit pas deux lignes. Les
// deux premieres sont des proprietes de securite ; la troisieme decide
// si la liste reste lisible au bout d'un mois.
//
// Les fixtures placent la vente de fevrier tres en arriere : elle est
// donc en retard sans qu'aucun test ait a manipuler l'horloge.

import { asUser, check, expectDenied, expectEqual, group } from './harness.mjs';
import { ids } from './fixtures.mjs';

const DENIED = '42501';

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

const refresh = (client) =>
  client
    .query('select public.refresh_notifications() as n')
    .then((r) => Number(r.rows[0].n));

const inboxOf = async (client, kind = null) => {
  const result = await client.query(
    `select kind, subject_id, occurred_on, title, body, read_at
       from public.notifications
      where ($1::public.notification_kind is null or kind = $1)
      order by occurred_on, title`,
    [kind],
  );
  return result.rows;
};

export async function run(client) {
  // ===================================================================
  group('Une alerte n atteint que son destinataire');
  // ===================================================================

  await asUser(client, ids.aManager, () => refresh(client));

  const vuesParLeResponsable = await asUser(client, ids.aManager, () =>
    inboxOf(client),
  );
  check(
    'le responsable recoit des alertes',
    vuesParLeResponsable.length > 0,
    `${vuesParLeResponsable.length} ligne(s)`,
  );

  // LA PROPRIETE CENTRALE. `user_id = auth.uid()` est la seule regle de
  // lecture : ni le responsable ni personne ne lit la boite d'un autre.
  const vuesParLAgent = await asUser(client, ids.aAgent, () => inboxOf(client));
  expectEqual(
    'l agent ne voit rien de la boite du responsable',
    vuesParLAgent.length,
    0,
  );

  const vuesParLAutreOrg = await asUser(client, ids.bManager, () =>
    inboxOf(client),
  );
  expectEqual(
    'une autre organisation ne voit rien',
    vuesParLAutreOrg.length,
    0,
  );

  // ===================================================================
  group('Le client ne peut rien ecrire');
  // ===================================================================

  await asUser(client, ids.aManager, async () => {
    expectEqual(
      'insertion refusee',
      await expectDenied(
        client,
        `insert into public.notifications
           (organization_id, farm_id, user_id, kind, subject_id,
            occurred_on, title, body)
         values ($1, $2, $3, 'inventory_low', $2, current_date, 'faux',
                 'ecrit depuis le client')`,
        [ids.orgA, ids.farmA1, ids.aManager],
      ),
      DENIED,
    );

    // REECRIRE LE TEXTE D'UNE ALERTE serait pire qu'en creer une fausse :
    // on ne verrait rien passer.
    expectEqual(
      'mise a jour refusee',
      await expectDenied(
        client,
        `update public.notifications set title = 'reecrit' where user_id = $1`,
        [ids.aManager],
      ),
      DENIED,
    );

    expectEqual(
      'suppression refusee',
      await expectDenied(
        client,
        'delete from public.notifications where user_id = $1',
        [ids.aManager],
      ),
      DENIED,
    );
  });

  // ===================================================================
  group('Rejouee, elle ne cree rien');
  // ===================================================================

  const secondPassage = await asUser(client, ids.aManager, () =>
    refresh(client),
  );
  expectEqual('un second appel ne cree aucune ligne', secondPassage, 0);

  const apresSecondPassage = await asUser(client, ids.aManager, () =>
    inboxOf(client),
  );
  expectEqual(
    'la boite n a pas grossi',
    apresSecondPassage.length,
    vuesParLeResponsable.length,
  );

  // ===================================================================
  group('Chaque role ne recoit que ce qui le regarde');
  // ===================================================================

  await asUser(client, ids.aAgent, () => refresh(client));
  const boiteAgent = await asUser(client, ids.aAgent, () => inboxOf(client));

  // L'AGENT NE SAIT RIEN DES CREANCES. Le titre d'une alerte de creance
  // porte le nom d'un client et un montant : la lui montrer ouvrirait une
  // donnee financiere a un role qui n'y a aucun acces par ailleurs.
  expectEqual(
    'aucune creance chez l agent',
    boiteAgent.filter((n) => n.kind === 'receivable_overdue').length,
    0,
  );
  check(
    'mais bien les collectes manquantes',
    boiteAgent.some((n) => n.kind === 'collection_missing'),
    boiteAgent.map((n) => n.kind).join(', '),
  );

  await asUser(client, ids.aOperator, () => refresh(client));
  const boiteGestionnaire = await asUser(client, ids.aOperator, () =>
    inboxOf(client),
  );
  check(
    'le gestionnaire recoit les creances',
    boiteGestionnaire.some((n) => n.kind === 'receivable_overdue'),
    boiteGestionnaire.map((n) => n.kind).join(', '),
  );
  expectEqual(
    'et pas les collectes manquantes, qu il ne ramasse pas',
    boiteGestionnaire.filter((n) => n.kind === 'collection_missing').length,
    0,
  );

  // ===================================================================
  group('Un role ne s abonne pas a ce qui ne le regarde pas');
  // ===================================================================

  const abonnementInterdit = await asUser(client, ids.aAgent, () =>
    callOrCode(
      client,
      `select public.set_notification_preference(
                'receivable_overdue', 'in_app', true)`,
    ),
  );
  check(
    'un agent ne peut pas s abonner aux creances',
    !abonnementInterdit.ok && abonnementInterdit.code === DENIED,
    abonnementInterdit.code ?? 'accepte',
  );

  const abonnementPermis = await asUser(client, ids.aAgent, () =>
    callOrCode(
      client,
      `select public.set_notification_preference(
                'collection_missing', 'in_app', true)`,
    ),
  );
  check(
    'mais bien aux collectes manquantes',
    abonnementPermis.ok,
    abonnementPermis.code ?? '',
  );

  // ===================================================================
  group('Un reglage coupe reellement l alerte');
  // ===================================================================

  await asUser(client, ids.aOperator, async () => {
    await client.query(
      `select public.set_notification_preference(
                'receivable_overdue', 'in_app', false)`,
    );
    await client.query(
      'select public.mark_notifications_read()',
    );
  });

  // La condition n'a pas change : la vente reste impayee. On efface les
  // lignes deja produites -- role de session, hors RLS -- pour que seule
  // la preference decide de ce que le passage suivant recree.
  await client.query(
    `delete from public.notifications
      where user_id = $1 and kind = 'receivable_overdue'`,
    [ids.aOperator],
  );

  await asUser(client, ids.aOperator, () => refresh(client));
  const apresCoupure = await asUser(client, ids.aOperator, () =>
    inboxOf(client, 'receivable_overdue'),
  );
  expectEqual(
    'plus aucune creance apres coupure',
    apresCoupure.length,
    0,
  );

  // ===================================================================
  group('Le stock alerte au seuil, et seulement au seuil');
  // ===================================================================

  // L'article des fixtures porte 500 kg et aucun seuil : `null` signifie
  // explicitement « ne me previens pas pour celui-la ».
  const sansSeuil = await asUser(client, ids.aAgent, () =>
    inboxOf(client, 'inventory_low'),
  );
  expectEqual('sans seuil, aucune alerte', sansSeuil.length, 0);

  await client.query(
    'update public.inventory_items set reorder_threshold = 100 where id = $1',
    [ids.itemA1],
  );

  await asUser(client, ids.aAgent, () => refresh(client));
  expectEqual(
    'un stock au-dessus du seuil n alerte pas',
    (await asUser(client, ids.aAgent, () => inboxOf(client, 'inventory_low')))
      .length,
    0,
  );

  await client.query(
    'update public.inventory_items set reorder_threshold = 600 where id = $1',
    [ids.itemA1],
  );

  await asUser(client, ids.aAgent, () => refresh(client));
  const sousLeSeuil = await asUser(client, ids.aAgent, () =>
    inboxOf(client, 'inventory_low'),
  );
  expectEqual('sous le seuil, une alerte', sousLeSeuil.length, 1);
  check(
    'elle nomme l article et la ferme',
    sousLeSeuil[0].title.includes('Aliment ponte') &&
      sousLeSeuil[0].body.includes('Ferme Conakry'),
    `${sousLeSeuil[0].title} / ${sousLeSeuil[0].body}`,
  );

  // TANT QU ELLE N EST PAS LUE, la meme condition n en cree pas d'autre.
  // Sans cette regle, un stock bas trois semaines produirait vingt-et-une
  // lignes identiques et la liste deviendrait illisible.
  await client.query(
    `update public.notifications set occurred_on = occurred_on - 1
      where user_id = $1 and kind = 'inventory_low'`,
    [ids.aAgent],
  );
  await asUser(client, ids.aAgent, () => refresh(client));
  expectEqual(
    'non lue, elle ne se dedouble pas le lendemain',
    (await asUser(client, ids.aAgent, () => inboxOf(client, 'inventory_low')))
      .length,
    1,
  );

  // La date est remise a aujourd'hui : la suite verifie la contrainte
  // d'unicite du jour, qu'un decalage rendrait muette.
  await client.query(
    `update public.notifications
        set occurred_on = (now() at time zone o.timezone)::date
       from public.organizations o
      where o.id = notifications.organization_id
        and notifications.user_id = $1
        and notifications.kind = 'inventory_low'`,
    [ids.aAgent],
  );

  // ===================================================================
  group('Les collectes manquantes sont bornees');
  // ===================================================================

  const manquantes = await asUser(client, ids.aAgent, () =>
    inboxOf(client, 'collection_missing'),
  );

  expectEqual('sept jours au plus', manquantes.length, 7);

  const aujourdhui = (
    await client.query(
      `select (now() at time zone o.timezone)::date as j
         from public.organizations o where o.id = $1`,
      [ids.orgA],
    )
  ).rows[0].j;

  // LE JOUR EN COURS EST EXCLU : la collecte se fait quand l'agent
  // ramasse, sans contrainte d'horaire. Reprocher a onze heures du matin
  // une collecte qui se fera a dix-sept serait un faux reproche.
  check(
    'le jour en cours n est jamais reproche',
    manquantes.every((n) => n.occurred_on < aujourdhui),
    manquantes.map((n) => n.occurred_on).join(', '),
  );

  // UNE FERME SANS POULES NE PRODUIT PAS D OEUFS. Ferme Kindia n'a aucun
  // arrivage : sans ce filtre elle reclamerait une collecte chaque jour.
  const fermesReclamees = new Set(manquantes.map((n) => n.subject_id));
  check(
    'une ferme sans cheptel ne reclame rien',
    !fermesReclamees.has(ids.farmA2),
    [...fermesReclamees].join(', '),
  );

  // ===================================================================
  group('Marquer comme lu');
  // ===================================================================

  const marquees = await asUser(client, ids.aAgent, () =>
    client
      .query('select public.mark_notifications_read() as n')
      .then((r) => Number(r.rows[0].n)),
  );
  check('tout se marque en un appel', marquees > 0, `${marquees}`);

  const restantes = await asUser(client, ids.aAgent, () =>
    client
      .query(
        'select count(*)::int as n from public.notifications where read_at is null',
      )
      .then((r) => r.rows[0].n),
  );
  expectEqual('plus aucune non lue', restantes, 0);

  const secondMarquage = await asUser(client, ids.aAgent, () =>
    client
      .query('select public.mark_notifications_read() as n')
      .then((r) => Number(r.rows[0].n)),
  );
  expectEqual('un second marquage ne touche rien', secondMarquage, 0);

  // LUE, MAIS PAS OUBLIEE. La contrainte d'unicite tient au-dela du
  // marquage : la meme journee ne produit pas une seconde ligne.
  await asUser(client, ids.aAgent, () => refresh(client));
  expectEqual(
    'le meme jour ne recree rien apres lecture',
    await asUser(client, ids.aAgent, () =>
      client
        .query(
          'select count(*)::int as n from public.notifications where read_at is null',
        )
        .then((r) => r.rows[0].n),
    ),
    0,
  );

  // ===================================================================
  group('Les reglages affiches disent ce qui concerne le role');
  // ===================================================================

  const reglages = await asUser(client, ids.aAgent, () =>
    client.query('select * from public.my_notification_preferences()'),
  );
  expectEqual(
    'trois alertes fois trois canaux',
    reglages.rows.length,
    9,
  );

  const concernes = reglages.rows
    .filter((r) => r.concerned)
    .map((r) => r.kind);
  check(
    'un agent est concerne par le stock et la collecte, pas la creance',
    new Set(concernes).size === 2 &&
      !concernes.includes('receivable_overdue'),
    [...new Set(concernes)].join(', '),
  );

  const parDefaut = reglages.rows.filter((r) => r.enabled).map((r) => r.channel);
  check(
    'par defaut, rien ne part hors de l application',
    parDefaut.every((c) => c === 'in_app'),
    [...new Set(parDefaut)].join(', '),
  );

  // ===================================================================
  group('Sans appartenance active, rien');
  // ===================================================================

  // L'equipe plateforme n'a aucun acces RLS aux donnees metier
  // (ADR-004) : elle ne doit donc recevoir aucune alerte d'exploitation.
  const cotePlateforme = await asUser(client, ids.platform, () =>
    refresh(client),
  );
  expectEqual('l equipe plateforme ne recoit rien', cotePlateforme, 0);

  // SEUL `active` OUVRE UN ACCES. Un compte invite mais pas encore entre,
  // un compte suspendu et un compte desactive lisent les memes tables que
  // les autres : si la production d'alertes ne verifiait pas le statut,
  // elle leur enverrait le nom des clients et les niveaux de stock d'une
  // organisation ou ils n'entrent plus.
  for (const [libelle, userId] of [
    ['invite mais pas encore entre', ids.aInvited],
    ['suspendu', ids.aSuspended],
    ['desactive', ids.aDisabled],
  ]) {
    expectEqual(
      `un compte ${libelle} ne recoit rien`,
      await asUser(client, userId, () => refresh(client)),
      0,
    );
  }
}
