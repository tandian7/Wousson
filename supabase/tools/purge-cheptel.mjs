// Efface le cheptel de fermes nommees, pour le ressaisir en deux
// categories (ADR-021).
//
// POURQUOI UN SCRIPT ET NON UNE MIGRATION. Une migration qui supprime le
// cheptel s'executerait chez chaque futur client rejouant le schema. Ici,
// on nomme les fermes, et rien d'autre n'est touche.
//
// CE QUI EST EFFACE, ET SEULEMENT CELA :
//   - `livestock_events` des fermes nommees ;
//   - `period_closures` des memes fermes. Sans cela, la ressaisie serait
//     refusee sur chaque mois clos, et on s'en apercevrait apres la
//     suppression. C'est une reouverture : le declencheur d'audit la
//     consigne dans `audit_log`, ligne par ligne.
//
// Les collectes, les stocks, les depenses et les ventes ne bougent pas.
//
// TROIS GESTES, DU PLUS SUR AU SEUL QUI ECRIVE :
//   node purge-cheptel.mjs                          liste les fermes
//   node purge-cheptel.mjs <ferme> [<ferme>...]     montre ce qui partirait
//   node purge-cheptel.mjs <ferme> ... --effacer    efface, en une transaction
//
// Une ferme se designe par son identifiant : deux organisations peuvent
// avoir chacune une « Ferme Kindia ».

import { connect } from '../tests/harness.mjs';

const args = process.argv.slice(2);
const ECRIRE = args.includes('--effacer');
const FERMES = args.filter((a) => a !== '--effacer');

const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

const client = await connect();

async function purge() {
  // LA MIGRATION D'ABORD. Purger avant elle, c'est ressaisir dans un
  // schema qui ne connait pas la categorie : tout redeviendrait un bloc.
  const {
    rows: [{ migree }],
  } = await client.query(
    `select exists (
       select 1 from information_schema.columns
        where table_schema = 'public'
          and table_name = 'livestock_events'
          and column_name = 'category'
     ) as migree`,
  );
  if (!migree) {
    throw new Error(
      'la migration du cheptel en deux categories n est pas appliquee : '
        + 'supabase db push d abord.',
    );
  }

  if (FERMES.length === 0) {
    const { rows } = await client.query(
      `select f.id, o.name as organisation, f.name as ferme,
              (select count(*) from public.livestock_events e
                where e.farm_id = f.id)::int as evenements,
              (select count(*) from public.period_closures c
                where c.farm_id = f.id)::int as clotures
         from public.farms f
         join public.organizations o on o.id = f.organization_id
        order by o.name, f.name`,
    );

    console.log(`\n${rows.length} ferme(s) :\n`);
    for (const r of rows) {
      console.log(
        `  ${r.id}  ${r.organisation} / ${r.ferme}`
          + `  (${r.evenements} evenement(s), ${r.clotures} mois clos)`,
      );
    }
    console.log('\nPour voir ce qui partirait : node purge-cheptel.mjs <ferme> ...');
    return;
  }

  const invalides = FERMES.filter((id) => !UUID.test(id));
  if (invalides.length > 0) {
    throw new Error(`identifiant(s) de ferme invalide(s) : ${invalides.join(', ')}`);
  }

  const { rows: fermes } = await client.query(
    `select f.id, o.name as organisation, f.name as ferme
       from public.farms f
       join public.organizations o on o.id = f.organization_id
      where f.id = any ($1::uuid[])`,
    [FERMES],
  );
  const inconnues = FERMES.filter((id) => !fermes.some((f) => f.id === id));
  if (inconnues.length > 0) {
    throw new Error(`ferme(s) inconnue(s) : ${inconnues.join(', ')}`);
  }

  // UN TRANSFERT A DEUX COTES. En effacer un seul laisserait de l'autre
  // cote des poules arrivees de nulle part, ou parties vers une ferme qui
  // ne se souvient plus de les avoir recues. On refuse, et on dit laquelle
  // ajouter.
  const { rows: orphelins } = await client.query(
    `select distinct f.id, f.name
       from public.livestock_events e
       join public.farms f on f.id = e.counterpart_farm_id
      where e.farm_id = any ($1::uuid[])
        and e.counterpart_farm_id is not null
        and not (e.counterpart_farm_id = any ($1::uuid[]))`,
    [FERMES],
  );
  if (orphelins.length > 0) {
    const liste = orphelins.map((f) => `${f.id} (${f.name})`).join(', ');
    throw new Error(
      `des transferts relient ces fermes a d autres, qui ne sont pas nommees : ${liste}. `
        + 'Nommez-les aussi, ou le cheptel de l une garderait la moitie d un mouvement.',
    );
  }

  const { rows: bilan } = await client.query(
    `select f.id,
            (select count(*) from public.livestock_events e
              where e.farm_id = f.id)::int as evenements,
            (select count(*) from public.period_closures c
              where c.farm_id = f.id)::int as clotures,
            (select string_agg(to_char(c.period_month, 'MM/YYYY'), ', '
                               order by c.period_month)
               from public.period_closures c
              where c.farm_id = f.id) as mois
       from public.farms f
      where f.id = any ($1::uuid[])`,
    [FERMES],
  );

  console.log(ECRIRE ? '\nEffacement :\n' : '\nCe qui partirait :\n');
  for (const f of fermes) {
    const b = bilan.find((x) => x.id === f.id);
    console.log(`  ${f.organisation} / ${f.ferme}`);
    console.log(`    ${b.evenements} evenement(s) de cheptel`);
    console.log(
      `    ${b.clotures} mois clos rouverts${b.mois ? ` : ${b.mois}` : ''}`,
    );
  }

  if (!ECRIRE) {
    console.log('\nRien n a ete ecrit. Ajoutez --effacer pour le faire.');
    return;
  }

  await client.query('begin');
  const events = await client.query(
    'delete from public.livestock_events where farm_id = any ($1::uuid[])',
    [FERMES],
  );
  const closures = await client.query(
    'delete from public.period_closures where farm_id = any ($1::uuid[])',
    [FERMES],
  );
  await client.query('commit');

  console.log(
    `\n${events.rowCount} evenement(s) et ${closures.rowCount} cloture(s) effaces.`,
  );
  console.log('Le cheptel se ressaisit depuis l application, categorie par categorie.');
}

try {
  await purge();
} catch (error) {
  await client.query('rollback').catch(() => {});
  console.error('Echec :', error.code ?? '', error.message);
  process.exitCode = 1;
} finally {
  await client.end();
}
