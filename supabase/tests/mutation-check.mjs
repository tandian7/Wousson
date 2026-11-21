// Verification de la suite elle-meme : on introduit volontairement trois
// failles, et on exige que les tests les detectent. Une suite qui reste
// verte face a une faille ne prouve rien.
import { readFileSync, readdirSync } from 'node:fs';
import { join } from 'node:path';
import { connect, report, reset } from './harness.mjs';
import { seed } from './fixtures.mjs';
import { run } from './rls.test.mjs';
import { run as runParity } from './permission-parity.mjs';
import { run as runPeriod } from './period-tracking.test.mjs';
import { run as runCategories } from './categories.test.mjs';
import { run as runEffacement } from './effacement.test.mjs';
import { run as runStripe } from './subscription-stripe.test.mjs';

const MUTATIONS = [
  ['fuite inter-organisations sur egg_collections',
   `drop policy egg_collections_select on public.egg_collections;
    create policy egg_collections_select on public.egg_collections
      for select to authenticated using (true);`],
  ['un membre suspendu redevient actif',
   `create or replace function app.is_org_member(p_organization_id uuid)
    returns boolean language sql stable security definer set search_path = ''
    as $f$ select exists (select 1 from public.organization_members om
      where om.organization_id = p_organization_id
        and om.user_id = (select auth.uid())) $f$;
    create or replace function app.current_user_farm_ids()
    returns uuid[] language sql stable security definer set search_path = ''
    as $f$ select coalesce(array_agg(distinct f.id), array[]::uuid[])
      from public.farms f join public.organization_members om
        on om.organization_id = f.organization_id
       and om.user_id = (select auth.uid()) $f$;`],
  ['TRUNCATE rendu a authenticated',
   `grant truncate on all tables in schema public to authenticated;`],
  // Cette faille ouvrait les depenses a l'agent terrain. Depuis l'ADR-020,
  // tout role client actif les lit : elle ne changeait plus rien. Celle-ci
  // viole la regle qui a survecu au retrait, les gestes repris a l'agent
  // appartiennent au seul gestionnaire.
  ['divergence interface / base : le responsable declare une mortalite',
   `drop policy livestock_events_insert on public.livestock_events;
    create policy livestock_events_insert on public.livestock_events
      for insert to authenticated
      with check (
        app.has_farm_access(farm_id)
        and app.has_org_role(
          organization_id,
          array['farm_manager', 'farm_operator']::public.org_role[]));`],
  // Le responsable ouvre ses fermes par `create_farm` (ADR-042) : la faille
  // frappe la fonction, que la sonde de parite appelle. Retirer la policy
  // `farms_insert`, reservee a la plateforme, ne changerait plus rien.
  ['divergence interface / base : le responsable perd la creation de ferme',
   `revoke execute on function public.create_farm(uuid, text, uuid, text)
      from authenticated;`],
  // Depuis ADR-008, l'idempotence ne repose plus que sur cette contrainte :
  // il n'y a plus de file locale pour dedoublonner en amont. Un reessai
  // apres coupure reseau creerait donc une seconde collecte, silencieusement.
  ['perte de l idempotence : la contrainte de rejeu disparait',
   `alter table public.egg_collections
      drop constraint egg_collections_operation_unique;`],

  // ADR-010 : une fonction d'agregat en `security definer` s'execute avec
  // les droits de son proprietaire, pas de l'appelant. RLS ne s'applique
  // plus, et la fonction devient un tunnel qui livre les chiffres d'un
  // concurrent. Rien a la relecture ne le signale : c'est un seul mot.
  ['tunnel multi-tenant : un agregat passe en security definer',
   `alter function public.production_by_period(uuid, public.period_grain, date, date)
      security definer;`],

  // ADR-021 : un taux de ponte divise par le total reste plausible a l'oeil.
  ['taux de ponte : les poussins reviennent au denominateur',
   `create or replace view public.daily_laying_rates
    with (security_invoker = true) as
    select c.organization_id, c.farm_id, c.collection_date, c.total_eggs,
      public.farm_population_at(c.farm_id, c.collection_date) as hens_present,
      round((c.total_eggs::numeric * 100)
        / nullif(public.farm_population_at(c.farm_id, c.collection_date), 0), 2)
        as laying_rate_percent
    from public.egg_collections c;`],

  // ADR-027 : un bloc qui en ouvrirait un autre. Le ramasseur vendrait,
  // le vendeur toucherait la caisse des depenses.
  ['blocs de gestes : un bloc quelconque ouvre tous les gestes',
   `create or replace function app.has_duty(
      p_organization_id uuid, p_duty public.member_duty)
    returns boolean language sql stable security definer set search_path = ''
    as $f$ select exists (select 1 from public.organization_members om
      where om.organization_id = p_organization_id
        and om.user_id = (select auth.uid())
        and om.status = 'active'
        and cardinality(om.duties) > 0) $f$;`],

  // ADR-028 : seule une mortalite s'efface. Une policy qui oublie le type
  // laisserait effacer un arrivage, et l'effectif deviendrait negatif.
  ['effacement : la policy oublie le type mortalite',
   `drop policy livestock_events_delete on public.livestock_events;
    create policy livestock_events_delete on public.livestock_events
      for delete to authenticated
      using (app.has_farm_access(farm_id));`],

  // ADR-038 : un impaye garde la saisie ouverte sept jours, pas toujours.
  // Une grace sans fin donnerait le produit a qui cesse de payer.
  ['grace : un impaye pilote ne suspend jamais',
   `create or replace function app.provider_grace()
    returns interval language sql immutable set search_path = ''
    as $f$ select interval '100 years' $f$;`],

  // ADR-038 : un client qui appelle lui-meme le renouvellement se
  // prolonge sans payer. Un seul `grant` suffit.
  ['renouvellement : la fonction du webhook est ouverte aux clients',
   `grant execute on function public.record_provider_renewal(
      text, text, text, text, numeric, public.currency_code, timestamptz, jsonb)
    to authenticated;`],
];

// Toutes les migrations EN ATTENTE, et non un nombre fige.
//
// Ce nombre etait code en dur a deux. Le jour ou trois migrations
// attendent, la plus ancienne n'est pas appliquee : les mutations
// s'executent alors sur un schema qui n'existe nulle part, et le
// resultat ne prouve rien. On lit ce que la base sait deja avoir.
const migrations = join(process.cwd(), '..', 'migrations');

async function pendingMigrations(client) {
  const applied = await client.query(
    'select version from supabase_migrations.schema_migrations',
  );
  const known = new Set(applied.rows.map((r) => r.version));
  return readdirSync(migrations)
    .filter((name) => name.endsWith('.sql'))
    .sort()
    .filter((name) => !known.has(name.split('_')[0]));
}

// `MUTATION=texte npm run test:mutations` ne rejoue que les failles dont le
// libelle contient ce texte : pour verifier une faille sans attendre les
// cinquante minutes de la suite entiere. Sans la variable, toutes passent.
const only = process.env.MUTATION;
const selected = MUTATIONS.filter(([label]) => !only || label.includes(only));

let allDetected = selected.length > 0;
for (const [label, sql] of selected) {
  const c = await connect();
  await c.query('begin');
  let failures = 0;
  try {
    // REMISE A ZERO AVANT CHAQUE FAILLE. Le harnais accumule ses
    // resultats dans un module, partage par toutes les iterations. Sans
    // cela, la faille numero deux herite des echecs de la numero un et
    // passe pour detectee sans l'etre, le controleur cesserait de
    // controler, en silence.
    reset();

    for (const m of await pendingMigrations(c)) {
      await c.query(readFileSync(join(migrations, m), 'utf8'));
    }
    await c.query(sql);
    await seed(c);
    await run(c);
    await runParity(c);
    await runPeriod(c);
    await runCategories(c);
    await runEffacement(c);
    await runStripe(c);
    // report() imprime ; on veut juste le compte.
    const originalLog = console.log;
    console.log = () => {};
    failures = report();
    console.log = originalLog;
  } catch (e) {
    failures = -1;
  } finally {
    await c.query('rollback');
    await c.end();
  }
  const detected = failures !== 0;
  allDetected &&= detected;
  console.log(`  ${detected ? '\x1b[32mdetectee\x1b[0m' : '\x1b[31mNON DETECTEE\x1b[0m'}  ${label}` +
              (failures > 0 ? `  (${failures} verification(s) en echec)` : ''));
}
console.log(
  allDetected
    ? `\nLes ${selected.length} failles sont detectees : la suite est capable d echouer.`
    : '\nUne faille est passee inapercue : la suite ne protege pas.',
);
process.exit(allDetected ? 0 : 1);
