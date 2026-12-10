// Le prix affiche sur le site est celui que le serveur reclame (ADR-023).
//
// La page Tarifs lit `PRICE` dans `apps/web/src/content/site.ts`. Rien ne
// le relie a `plan_prices` a la compilation : un prix change en base, et
// la page mentirait au client qui s'inscrit sur sa foi.

import { readFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

import { expectEqual, group } from './harness.mjs';

const here = dirname(fileURLToPath(import.meta.url));
const SITE = join(here, '..', '..', 'apps', 'web', 'src', 'content', 'site.ts');

/** Les chiffres d'une chaine affichee : « 17 € » donne 17. */
const chiffres = (texte) => Number(texte.replace(/[^0-9]/g, ''));

export async function run(client) {
  group('Prix publies sur le site (ADR-023)');

  const source = readFileSync(SITE, 'utf8');
  const bloc = source.match(/export const PRICE = \{([\s\S]*?)\}/)?.[1] ?? '';
  const champ = (nom) => bloc.match(new RegExp(`${nom}:\\s*'([^']*)'`))?.[1];
  const essai = Number(bloc.match(/trialDays:\s*(\d+)/)?.[1]);

  const { rows } = await client.query(
    `select pp.currency, pp.billing_interval::text as billing_interval,
            pp.amount::numeric as amount, p.trial_days
       from public.plan_prices pp
       join public.plans p on p.id = pp.plan_id
      where p.code = 'standard' and pp.is_active`,
  );
  const mensuel = rows.filter((r) => r.billing_interval === 'month');
  const prix = Object.fromEntries(mensuel.map((r) => [r.currency, Number(r.amount)]));

  // Le site ne publie que l'euro : le prix en francs guineens reste en
  // base pour le reglement, pas sur la page.
  expectEqual('le prix en euros est celui de la base', chiffres(champ('eur') ?? ''), prix.EUR);
  expectEqual('la duree d essai est celle du plan', essai, rows[0]?.trial_days);
}
