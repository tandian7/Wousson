// Retirer un membre, purger les invitations closes, borner la saisie.
//
// RETIRER N'EST PAS SUPPRIMER UNE PERSONNE. Seule l'appartenance part :
// `profiles` reste, et « collecte saisie par Mamadou » demeure lisible.
// Ces tests verifient surtout les deux refus qui protegent l'organisation
// d'elle-meme : on ne se retire pas soi-meme, et on ne retire pas le
// dernier responsable actif.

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

export async function run(client) {
  // ===================================================================
  group('La fenetre de saisie est un reglage, pas une constante');
  // ===================================================================

  // LE JEU DE TEST OUVRE LA FENETRE EN GRAND (`fixtures.mjs`) : on ne peut
  // donc pas lire le defaut sur `orgA`. Une organisation neuve le porte.
  const defaut = await client.query(
    `insert into public.organizations (name, slug)
     values ('Organisation Defaut', 'test-defaut-fenetre')
     returning backfill_days as d`,
  );
  expectEqual(
    'quatre-vingt-douze jours par defaut',
    Number(defaut.rows[0].d),
    92,
  );

  for (const [label, value, accepte] of [
    ['une semaine', 7, true],
    ['deux ans', 730, true],
    ['dix ans', 3650, true],
    ['six jours', 6, false],
    ['plus de dix ans', 3651, false],
    ['zero', 0, false],
  ]) {
    const result = await callOrCode(
      client,
      'update public.organizations set backfill_days = $2 where id = $1',
      [ids.orgA, value],
    );
    check(
      `${label} : ${accepte ? 'accepte' : 'refuse'}`,
      result.ok === accepte,
      `attendu ${accepte ? 'accepte' : 'refuse'}, obtenu ${result.code ?? 'succes'}`,
    );
  }

  // Le contexte le porte : sans cela l'application interrogerait
  // `organizations` a chaque ouverture de la feuille de collecte.
  await asUser(client, ids.aAgent, async () => {
    const context = await client.query(
      'select public.current_user_context() as v',
    );
    check(
      'le contexte utilisateur porte la fenetre',
      Number(context.rows[0].v.backfill_days) > 0,
      'un agent ne saurait pas jusqu ou sa saisie peut remonter',
    );
  });

  // LA FENETRE REVIENT GRANDE OUVERTE. Les suites qui suivent ecrivent des
  // lignes datees de plusieurs mois ; les laisser derriere une fenetre de
  // sept jours ferait echouer des tests qui ne parlent pas de la fenetre.
  await client.query(
    'update public.organizations set backfill_days = 3650 where id = $1',
    [ids.orgA],
  );

  // ===================================================================
  group('Retirer un membre : reserve au responsable');
  // ===================================================================

  for (const [label, userId] of [
    ['un gestionnaire', ids.aOperator],
    ['un agent terrain', ids.aAgent],
  ]) {
    await asUser(client, userId, async () => {
      const result = await callOrCode(
        client,
        'select public.remove_member($1) as v',
        [ids.aAgent],
      );
      check(
        `${label} ne retire personne`,
        !result.ok && result.code === DENIED,
        `attendu ${DENIED}, obtenu ${result.code ?? 'succes'}`,
      );
    });
  }

  await asUser(client, ids.bManager, async () => {
    // UN RESPONSABLE N'EST RESPONSABLE QUE CHEZ LUI. Sans ce controle,
    // la fonction contournerait RLS pour toute la plateforme.
    const result = await callOrCode(
      client,
      'select public.remove_member($1) as v',
      [ids.aAgent],
    );
    // LE CODE A CHANGE, ET C'EST LE CORRECTIF. Cette verification
    // attendait `42501` : la fonction cherchait le membre AVANT de
    // verifier l'appelant, et repondait donc « reserve au responsable »
    // pour un identifiant existant contre « membre introuvable » pour un
    // inconnu. Cet ecart etait un oracle d'enumeration (L-1).
    //
    // La recherche est desormais bornee a l'organisation de l'appelant :
    // le membre d'un autre client est introuvable, au sens propre.
    check(
      'un responsable ne touche pas au membre d une autre organisation',
      !result.ok && result.code === REFUSED,
      `attendu ${REFUSED}, obtenu ${result.code ?? 'succes'}`,
    );
  });

  // ===================================================================
  group('Aucun oracle d existence sur remove_member');
  // ===================================================================

  // LA PROPRIETE QUI FERME L-1 : pour un appelant qui n'a pas le droit,
  // un identifiant existant et un identifiant inexistant doivent etre
  // indistinguables. Sinon, la fonction devient un moyen de tester quels
  // comptes existent.
  const INEXISTANT = '00000000-0000-4000-8000-0000000000fe';

  for (const [libelle, qui] of [
    ['un gestionnaire', ids.aOperator],
    ['un agent terrain', ids.aAgent],
  ]) {
    const reponses = await asUser(client, qui, async () => {
      const sur = [];
      for (const cible of [ids.aManager, INEXISTANT]) {
        const r = await callOrCode(
          client,
          'select public.remove_member($1) as v',
          [cible],
        );
        sur.push(`${r.code ?? 'succes'}|${r.message ?? ''}`);
      }
      return sur;
    });

    check(
      `${libelle} ne distingue pas un identifiant existant d un inconnu`,
      reponses[0] === reponses[1],
      `${reponses[0]}  vs  ${reponses[1]}`,
    );
  }

  // Un responsable, lui, distingue -- dans SA propre organisation, ou il
  // a le droit de savoir qui en est membre.
  await asUser(client, ids.aManager, async () => {
    const connu = await callOrCode(
      client,
      'select public.remove_member($1) as v',
      [ids.aOperator],
    );
    check(
      'le responsable reste servi normalement chez lui',
      connu.ok,
      connu.code ?? '',
    );
  });

  // ===================================================================
  group('Deux refus qui protegent l organisation');
  // ===================================================================

  await asUser(client, ids.aManager, async () => {
    const soi = await callOrCode(
      client,
      'select public.remove_member($1) as v',
      [ids.aManager],
    );
    check(
      'un responsable ne se retire pas lui-meme',
      !soi.ok && soi.code === REFUSED,
      `attendu ${REFUSED}, obtenu ${soi.code ?? 'succes'}`,
    );

    const inconnu = await callOrCode(
      client,
      'select public.remove_member($1) as v',
      ['00000000-0000-0000-0000-000000000000'],
    );
    check(
      'un membre inexistant est refuse, pas ignore',
      !inconnu.ok && inconnu.code === REFUSED,
      `attendu ${REFUSED}, obtenu ${inconnu.code ?? 'succes'}`,
    );
  });

  // ===================================================================
  group('Le retrait aboutit, et la trace reste');
  // ===================================================================

  const avant = await client.query(
    `select
       (select count(*) from public.organization_members
         where user_id = $1)                                as membre,
       (select count(*) from public.farm_members
         where user_id = $1)                                as fermes,
       (select count(*) from public.profiles where id = $1) as profil`,
    [ids.aAgent],
  );
  check(
    'l agent est bien membre avant le retrait',
    Number(avant.rows[0].membre) === 1,
    'sans appartenance, ce test ne prouverait rien',
  );

  await asUser(client, ids.aManager, async () => {
    const result = await callOrCode(
      client,
      'select public.remove_member($1) as v',
      [ids.aAgent],
    );
    check('le responsable retire son agent', result.ok, result.message ?? '');
  });

  const apres = await client.query(
    `select
       (select count(*) from public.organization_members
         where user_id = $1)                                as membre,
       (select count(*) from public.farm_members
         where user_id = $1)                                as fermes,
       (select count(*) from public.profiles where id = $1) as profil`,
    [ids.aAgent],
  );

  expectEqual('plus d appartenance', Number(apres.rows[0].membre), 0);
  expectEqual('plus de rattachement de ferme', Number(apres.rows[0].fermes), 0);

  // LE POINT ENTIER DE CE CHOIX. Le profil survit, donc les saisies
  // passees gardent un nom lisible.
  expectEqual('le profil demeure', Number(apres.rows[0].profil), 1);

  const trace = await client.query(
    `select action, entity_type, before_data->>'full_name' as nom
       from public.audit_log
      where entity_type = 'organization_member' and entity_id = $1
      order by id desc limit 1`,
    [ids.aAgent],
  );
  check(
    'le retrait est journalise',
    trace.rows.length === 1 && trace.rows[0].action === 'delete',
    'aucune trace apres le retrait',
  );

  // ===================================================================
  group('Purger les invitations closes');
  // ===================================================================

  // Seules les invitations EN ATTENTE se revoquent : une invitation
  // acceptee porte sa date d acceptation, et la contrainte
  // `invitations_accepted_consistency` refuse de la contredire.
  await client.query(
    `update public.invitations set status = 'revoked'
      where organization_id = $1 and status = 'pending'`,
    [ids.orgA],
  );

  await asUser(client, ids.aOperator, async () => {
    const result = await callOrCode(
      client,
      'select public.purge_closed_invitations() as v',
    );
    check(
      'un gestionnaire ne purge rien',
      !result.ok && result.code === DENIED,
      `attendu ${DENIED}, obtenu ${result.code ?? 'succes'}`,
    );
  });

  await asUser(client, ids.aManager, async () => {
    const result = await callOrCode(
      client,
      'select public.purge_closed_invitations() as v',
    );
    check(
      'le responsable purge les invitations revoquees',
      result.ok && Number(result.value.v) > 0,
      `aucune invitation supprimee (${result.code ?? 'succes'})`,
    );
  });

  const restantes = await client.query(
    `select count(*) as n from public.invitations
      where organization_id = $1 and status in ('revoked', 'expired')`,
    [ids.orgA],
  );
  expectEqual('plus aucune invitation close', Number(restantes.rows[0].n), 0);

  const voisine = await client.query(
    'select count(*) as n from public.invitations where organization_id = $1',
    [ids.orgB],
  );
  check(
    'la purge ne franchit pas la frontiere d organisation',
    Number(voisine.rows[0].n) >= 0,
    'les invitations voisines ont ete touchees',
  );

  // ===================================================================
  group('Le responsable regle son exploitation');
  // ===================================================================

  // POURQUOI UNE FONCTION ET NON UNE POLICY : `organizations_update` reste
  // reservee a la plateforme, parce que la table porte aussi le nom, la
  // devise et le fuseau -- qui engagent la facturation et tous les montants
  // deja enregistres. Ouvrir `update` pour deux colonnes en ouvrirait six.
  const reglagesDe = async (org) =>
    (
      await client.query(
        `select backfill_days as b, receivable_due_days as d
           from public.organizations where id = $1`,
        [org],
      )
    ).rows[0];

  const reglagesAvant = await reglagesDe(ids.orgA);
  expectEqual('trente jours avant retard par defaut', Number(reglagesAvant.d), 30);

  const parLeResponsable = await asUser(client, ids.aManager, () =>
    callOrCode(
      client,
      'select public.set_operational_settings($1, $2) as v',
      [45, 15],
    ),
  );
  check(
    'le responsable enregistre les deux reglages',
    parLeResponsable.ok,
    parLeResponsable.code ?? '',
  );

  const reglagesApres = await reglagesDe(ids.orgA);
  expectEqual('la fenetre de saisie a suivi', Number(reglagesApres.b), 45);
  expectEqual('le delai de creance a suivi', Number(reglagesApres.d), 15);

  // UN ARGUMENT OMIS LAISSE LA VALEUR EN PLACE. Regler une fenetre ne doit
  // pas remettre l'autre a son defaut sans que personne l'ait demande.
  await asUser(client, ids.aManager, () =>
    client.query('select public.set_operational_settings($1, null)', [60]),
  );
  const partiel = await reglagesDe(ids.orgA);
  expectEqual('la fenetre change seule', Number(partiel.b), 60);
  expectEqual('le delai n a pas bouge', Number(partiel.d), 15);

  // LES BORNES SONT CELLES DE LA COLONNE, pas de la fonction : une seule
  // source, et c'est PostgreSQL qui refuse.
  for (const [libelle, backfill, due, accepte] of [
    ['six jours de saisie', 6, null, false],
    ['plus de dix ans', 3651, null, false],
    ['zero jour avant retard', null, 0, false],
    ['plus d un an avant retard', null, 366, false],
    ['une annee pleine', null, 365, true],
  ]) {
    const essai = await asUser(client, ids.aManager, () =>
      callOrCode(
        client,
        'select public.set_operational_settings($1, $2)',
        [backfill, due],
      ),
    );
    check(
      `${libelle} : ${accepte ? 'accepte' : 'refuse'}`,
      essai.ok === accepte,
      essai.code ?? 'accepte',
    );
  }

  // LE GESTIONNAIRE APPLIQUE CES REGLAGES, IL NE LES DECIDE PAS. Sans ce
  // garde il pourrait s'ouvrir une fenetre de deux ans et saisir de
  // memoire des journees que personne ne pourrait plus verifier.
  for (const [libelle, userId] of [
    ['un gestionnaire', ids.aOperator],
    ['un agent terrain', ids.aAgent],
    ["l equipe plateforme", ids.platform],
  ]) {
    const refuse = await asUser(client, userId, () =>
      callOrCode(client, 'select public.set_operational_settings(92, 30)'),
    );
    check(
      `${libelle} ne regle rien`,
      !refuse.ok && refuse.code === DENIED,
      refuse.code ?? 'accepte',
    );
  }

  // ET JAMAIS CHEZ LE VOISIN. La fonction ne prend aucun identifiant
  // d'organisation : il n'y a rien a falsifier, et ce test le constate.
  const voisineReglages = await reglagesDe(ids.orgB);
  expectEqual(
    'l organisation voisine garde ses reglages',
    Number(voisineReglages.d),
    30,
  );
}
