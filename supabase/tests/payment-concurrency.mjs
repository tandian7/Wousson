// Deux paiements simultanes sur le meme solde.
//
// POURQUOI CE FICHIER EST SEPARE DE LA SUITE. Le harnais principal fait
// tout dans UNE transaction annulee : c'est ce qui lui permet de tourner
// contre la base reelle sans rien y laisser. Une course entre deux
// transactions ne peut pas s'observer de l'interieur d'une seule -- il
// faut deux connexions qui valident vraiment.
//
// CE SCRIPT ECRIT DONC EN BASE, puis efface ce qu'il a cree -- une vente
// de 100 et ses paiements, supprimes dans un `finally`. Il n'est pas
// enregistre dans `run.mjs` : on le lance a la main.
//
// TROIS PREREQUIS, et ils expliquent pourquoi il ne tourne pas dans la
// verification ordinaire :
//
//   1. la migration `20260901114345` doit etre APPLIQUEE -- un
//      declencheur ne s'installe pas dans une transaction annulee que
//      l'autre connexion ne verrait pas ;
//   2. les fixtures doivent exister VRAIMENT dans la base visee, et non
//      dans une transaction : ce script insere une vente rattachee a
//      l'organisation A et a la ferme A1 ;
//   3. on accepte d'ecrire dans la base visee, puis d'y effacer.
//
// D'OU LA BASE DEDIEE. Le harnais vise par defaut le projet lie, c'est-a-
// dire la production. Pour ce script, on lui en designe une autre :
//
//   supabase start
//   SUPABASE_DB_URL="postgresql://postgres:postgres@127.0.0.1:54322/postgres?sslmode=disable" \
//     npm run test:concurrency
//
// `SUPABASE_DB_URL` n'a pas de valeur par defaut : sans elle le script
// viserait la production, et c'est precisement ce qu'on evite.
//
// La primitive sur laquelle tout repose -- `for no key update` serialise
// deux transactions sur la meme ligne -- se verifie, elle, SANS rien
// ecrire : deux connexions prennent le verrou sur une ligne existante, la
// seconde attend, et les deux transactions sont annulees.
//
// LA PROPRIETE MESUREE : sur un solde de 100, deux paiements de 60 lances
// en meme temps. Un seul doit aboutir, et le total encaisse ne doit jamais
// depasser 100.

import { connect } from './harness.mjs';
import { ids } from './fixtures.mjs';

const VIOLATION = '23514';

const attendre = (ms) => new Promise((r) => setTimeout(r, ms));

async function main() {
  const arbitre = await connect();
  const a = await connect();
  const b = await connect();

  let venteId = null;
  let echecs = 0;

  const dire = (ok, libelle, detail = '') => {
    if (!ok) echecs += 1;
    console.log(`  ${ok ? 'ok  ' : 'ECHEC'} ${libelle}${detail ? '  ' + detail : ''}`);
  };

  try {
    const vente = await arbitre.query(
      `insert into public.sales
         (organization_id, farm_id, sale_type, quantity, unit, unit_price,
          currency, status, occurred_on, operation_id)
       values ($1, $2, 'eggs', 1, 'alveole', 100, 'GNF', 'confirmed',
               current_date, gen_random_uuid())
       returning id`,
      [ids.orgA, ids.farmA1],
    );
    venteId = vente.rows[0].id;
    console.log(`\nVente de 100 creee : ${venteId}\n`);

    const paiement = (client, montant) =>
      client.query(
        `insert into public.payments
           (organization_id, sale_id, amount, currency, method, paid_on,
            operation_id)
         values ($1, $2, $3, 'GNF', 'cash', current_date, gen_random_uuid())`,
        [ids.orgA, venteId, montant],
      );

    await a.query('begin');
    await b.query('begin');

    // A insere et NE VALIDE PAS : il garde le verrou de la ligne de vente.
    await paiement(a, 60);

    // B tente le sien. Il doit se BLOQUER sur ce verrou, pas echouer tout
    // de suite : c'est la difference entre une serialisation et une
    // course perdue.
    let bTermine = false;
    const bPromesse = paiement(b, 60)
      .then(() => ({ ok: true }))
      .catch((e) => ({ ok: false, code: e.code, message: e.message }))
      .finally(() => {
        bTermine = true;
      });

    await attendre(700);
    dire(
      !bTermine,
      'le second paiement attend le verrou au lieu de passer',
      bTermine ? '(il a repondu avant la validation du premier)' : '',
    );

    await a.query('commit');
    const resultatB = await bPromesse;

    dire(
      !resultatB.ok && resultatB.code === VIOLATION,
      'une fois le premier valide, le second est refuse',
      resultatB.ok ? '(ACCEPTE)' : `${resultatB.code}`,
    );

    await b.query('rollback');

    const total = await arbitre.query(
      `select coalesce(sum(amount), 0) as t from public.payments
        where sale_id = $1 and status = 'confirmed'`,
      [venteId],
    );
    const encaisse = Number(total.rows[0].t);
    dire(encaisse === 60, 'un seul paiement a abouti', `total = ${encaisse}`);
    dire(encaisse <= 100, 'le total n a jamais depasse la vente');

    const solde = await arbitre.query(
      'select outstanding_amount from public.sale_balances where sale_id = $1',
      [venteId],
    );
    dire(
      Number(solde.rows[0].outstanding_amount) >= 0,
      'le solde reste positif',
      `= ${solde.rows[0].outstanding_amount}`,
    );
  } catch (error) {
    console.error('\nErreur pendant le test :', error.code ?? '', error.message);
    echecs += 1;
  } finally {
    // NETTOYAGE, quoi qu'il arrive. Ce script ecrit vraiment : laisser une
    // vente de test dans la base d'un client serait pire que le defaut
    // qu'il cherche.
    if (venteId) {
      await arbitre.query('delete from public.payments where sale_id = $1', [
        venteId,
      ]);
      await arbitre.query('delete from public.sales where id = $1', [venteId]);
      console.log('\nVente et paiements de test effaces.');
    }
    await a.end();
    await b.end();
    await arbitre.end();
  }

  console.log(
    echecs === 0
      ? '\nLa serialisation tient : un seul paiement passe.'
      : `\n${echecs} verification(s) en echec.`,
  );
  process.exit(echecs === 0 ? 0 : 1);
}

await main();
