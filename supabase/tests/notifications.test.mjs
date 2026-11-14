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
  const vuesParLeGestionnaire = await asUser(client, ids.aOperator2, () =>
    inboxOf(client),
  );
  expectEqual(
    'un gestionnaire ne voit rien de la boite du responsable',
    vuesParLeGestionnaire.length,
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

  // Depuis l'ADR-020, les trois alertes concernent les deux roles : le
  // gestionnaire ramasse les oeufs ET tient les creances. La separation
  // qui tenait ici etait celle de l'agent terrain, sans acces aux finances.
  for (const [libelle, userId] of [
    ['le gestionnaire', ids.aOperator],
    ['le second gestionnaire', ids.aOperator2],
  ]) {
    await asUser(client, userId, () => refresh(client));
    const boite = await asUser(client, userId, () => inboxOf(client));
    const recues = boite.map((n) => n.kind).join(', ');

    check(
      `${libelle} recoit les creances`,
      boite.some((n) => n.kind === 'receivable_overdue'),
      recues,
    );
    check(
      `${libelle} recoit les collectes manquantes, qu il ramasse`,
      boite.some((n) => n.kind === 'collection_missing'),
      recues,
    );
  }

  // ===================================================================
  group('Un role ne s abonne pas a ce qui ne le regarde pas');
  // ===================================================================
  //
  // Plus aucune alerte n'echappe a un role client : le garde-fou de
  // `set_notification_preference` ne se declenche donc plus avec l'audience
  // reelle. Il reste le seul rempart le jour ou elle se resserrera, et se
  // verifie sur une audience retrecie le temps de ce groupe.

  await client.query('savepoint audience_retrecie');
  await client.query(
    `create or replace function app.notification_audience(
       p_kind public.notification_kind
     )
     returns public.org_role[]
     language sql
     immutable
     set search_path = ''
     as $fn$
       select case p_kind
         when 'receivable_overdue' then
           array['farm_manager']::public.org_role[]
         else
           array['farm_manager', 'farm_operator']::public.org_role[]
       end;
     $fn$`,
  );

  const abonnementInterdit = await asUser(client, ids.aOperator2, () =>
    callOrCode(
      client,
      `select public.set_notification_preference(
                'receivable_overdue', 'in_app', true)`,
    ),
  );
  check(
    'hors de l audience, l abonnement est refuse',
    !abonnementInterdit.ok && abonnementInterdit.code === DENIED,
    abonnementInterdit.code ?? 'accepte',
  );

  const abonnementPermis = await asUser(client, ids.aOperator2, () =>
    callOrCode(
      client,
      `select public.set_notification_preference(
                'collection_missing', 'in_app', true)`,
    ),
  );
  check(
    'dans l audience, il passe',
    abonnementPermis.ok,
    abonnementPermis.code ?? '',
  );

  await client.query('rollback to savepoint audience_retrecie');
  await client.query('release savepoint audience_retrecie');

  const abonnementReel = await asUser(client, ids.aOperator2, () =>
    callOrCode(
      client,
      `select public.set_notification_preference(
                'receivable_overdue', 'in_app', true)`,
    ),
  );
  check(
    'avec l audience reelle, le gestionnaire s abonne aux creances',
    abonnementReel.ok,
    abonnementReel.code ?? '',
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
  // lignes deja produites, role de session, hors RLS, pour que seule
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
  const sansSeuil = await asUser(client, ids.aOperator2, () =>
    inboxOf(client, 'inventory_low'),
  );
  expectEqual('sans seuil, aucune alerte', sansSeuil.length, 0);

  await client.query(
    'update public.inventory_items set reorder_threshold = 100 where id = $1',
    [ids.itemA1],
  );

  await asUser(client, ids.aOperator2, () => refresh(client));
  expectEqual(
    'un stock au-dessus du seuil n alerte pas',
    (await asUser(client, ids.aOperator2, () => inboxOf(client, 'inventory_low')))
      .length,
    0,
  );

  await client.query(
    'update public.inventory_items set reorder_threshold = 600 where id = $1',
    [ids.itemA1],
  );

  await asUser(client, ids.aOperator2, () => refresh(client));
  const sousLeSeuil = await asUser(client, ids.aOperator2, () =>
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
    [ids.aOperator2],
  );
  await asUser(client, ids.aOperator2, () => refresh(client));
  expectEqual(
    'non lue, elle ne se dedouble pas le lendemain',
    (await asUser(client, ids.aOperator2, () => inboxOf(client, 'inventory_low')))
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
    [ids.aOperator2],
  );

  // ===================================================================
  group('Les collectes manquantes sont bornees');
  // ===================================================================

  const manquantes = await asUser(client, ids.aOperator2, () =>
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

  // LE JOUR EN COURS EST EXCLU : la collecte se fait quand on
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

  const marquees = await asUser(client, ids.aOperator2, () =>
    client
      .query('select public.mark_notifications_read() as n')
      .then((r) => Number(r.rows[0].n)),
  );
  check('tout se marque en un appel', marquees > 0, `${marquees}`);

  const restantes = await asUser(client, ids.aOperator2, () =>
    client
      .query(
        'select count(*)::int as n from public.notifications where read_at is null',
      )
      .then((r) => r.rows[0].n),
  );
  expectEqual('plus aucune non lue', restantes, 0);

  const secondMarquage = await asUser(client, ids.aOperator2, () =>
    client
      .query('select public.mark_notifications_read() as n')
      .then((r) => Number(r.rows[0].n)),
  );
  expectEqual('un second marquage ne touche rien', secondMarquage, 0);

  // LUE, MAIS PAS OUBLIEE. La contrainte d'unicite tient au-dela du
  // marquage : la meme journee ne produit pas une seconde ligne.
  await asUser(client, ids.aOperator2, () => refresh(client));
  expectEqual(
    'le meme jour ne recree rien apres lecture',
    await asUser(client, ids.aOperator2, () =>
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

  const reglages = await asUser(client, ids.aOperator2, () =>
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
    'un gestionnaire est concerne par les trois alertes',
    new Set(concernes).size === 3,
    [...new Set(concernes)].join(', '),
  );

  const parDefaut = reglages.rows.filter((r) => r.enabled).map((r) => r.channel);
  check(
    'par defaut, rien ne part hors de l application',
    parDefaut.every((c) => c === 'in_app'),
    [...new Set(parDefaut)].join(', '),
  );

  // ===================================================================
  group('Supprimer une alerte');
  // ===================================================================

  const boite = (userId) =>
    asUser(client, userId, async () => {
      const r = await client.query(
        'select id, kind, read_at from public.notifications order by created_at, id',
      );
      return r.rows;
    });

  const dismiss = (userId, liste) =>
    asUser(client, userId, () =>
      callOrCode(client, 'select public.dismiss_notifications($1) as n', [
        liste,
      ]),
    );

  // Une non lue, pour prouver que la suppression n'attend pas la lecture.
  await asUser(client, ids.bManager, () => refresh(client));
  // Le seuil pose plus haut vaut aussi pour le responsable : sa boite est
  // mise a jour avant d'etre mesuree.
  await asUser(client, ids.aManager, () => refresh(client));
  const avantB = await boite(ids.bManager);
  const avantA = await boite(ids.aManager);
  check(
    'les deux boites ont de quoi supprimer',
    avantA.length > 0 && avantB.length > 0,
    `${avantA.length} et ${avantB.length} ligne(s)`,
  );

  // Pas l'alerte de stock : elle sert plus bas.
  const cible = avantA.find((ligne) => ligne.kind !== 'inventory_low').id;

  // LA PROPRIETE DE SECURITE : on ne supprime que dans sa propre boite.
  const parUnAutre = await dismiss(ids.bManager, [cible]);
  expectEqual(
    'supprimer l alerte d un autre ne supprime rien',
    Number(parUnAutre.value?.n),
    0,
  );
  expectEqual(
    'la boite visee est intacte',
    (await boite(ids.aManager)).length,
    avantA.length,
  );

  const supprimee = await dismiss(ids.aManager, [cible]);
  expectEqual('son destinataire la supprime', Number(supprimee.value?.n), 1);

  const apresA = await boite(ids.aManager);
  expectEqual('elle quitte sa boite', apresA.length, avantA.length - 1);
  check(
    'elle n y figure plus',
    apresA.every((ligne) => ligne.id !== cible),
  );

  const nonLue = avantB.find((ligne) => ligne.read_at === null);
  check('une alerte non lue existe', nonLue !== undefined);
  if (nonLue) {
    const r = await dismiss(ids.bManager, [nonLue.id]);
    expectEqual('une non lue se supprime aussi', Number(r.value?.n), 1);
  }

  expectEqual(
    'rejouee, la suppression ne supprime rien',
    Number((await dismiss(ids.aManager, [cible])).value?.n),
    0,
  );

  // LA LIGNE RESTE, MASQUEE : sans elle, la meme alerte reviendrait au
  // calcul suivant.
  const enBase = await client.query(
    'select dismissed_at, read_at from public.notifications where id = $1',
    [cible],
  );
  check(
    'la ligne reste en base, marquee supprimee et lue',
    enBase.rowCount === 1 &&
      enBase.rows[0].dismissed_at !== null &&
      enBase.rows[0].read_at !== null,
  );

  expectEqual(
    'le calcul suivant ne la reproduit pas',
    await asUser(client, ids.aManager, () => refresh(client)),
    0,
  );
  expectEqual(
    'la boite reste diminuee d une ligne',
    (await boite(ids.aManager)).length,
    avantA.length - 1,
  );

  // UN STOCK BAS SIGNALE HIER, SUPPRIME AUJOURD'HUI. Supprimer vaut
  // lecture, et une alerte lue se reproduit : sans garde, elle reviendrait
  // a l'instant, datee du jour.
  const stockBas = await client.query(
    `update public.notifications set occurred_on = occurred_on - 1
      where user_id = $1 and kind = 'inventory_low' and dismissed_at is null
      returning id`,
    [ids.aManager],
  );
  expectEqual('le responsable a une alerte de stock', stockBas.rowCount, 1);

  if (stockBas.rowCount === 1) {
    const stockId = stockBas.rows[0].id;
    await dismiss(ids.aManager, [stockId]);
    expectEqual(
      'supprimee aujourd hui, elle ne revient pas aujourd hui',
      await asUser(client, ids.aManager, () => refresh(client)),
      0,
    );

    // Le lendemain : la suppression date de la veille, le stock est
    // toujours bas.
    await client.query(
      `update public.notifications
          set dismissed_at = dismissed_at - interval '2 days'
        where id = $1`,
      [stockId],
    );
    expectEqual(
      'le lendemain, le stock toujours bas alerte de nouveau',
      await asUser(client, ids.aManager, () => refresh(client)),
      1,
    );
  }

  // Pas de « tout supprimer » par omission.
  expectEqual(
    'une liste vide est refusee',
    (await dismiss(ids.aManager, [])).code,
    '22023',
  );
  expectEqual(
    'une liste absente est refusee',
    (await dismiss(ids.aManager, null)).code,
    '22023',
  );

  expectEqual(
    'le client ne pose pas la marque lui-meme',
    await asUser(client, ids.aManager, () =>
      expectDenied(
        client,
        'update public.notifications set dismissed_at = now() where user_id = $1',
        [ids.aManager],
      ),
    ),
    DENIED,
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
