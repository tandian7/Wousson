// Le registre des adaptateurs.
//
// C'EST LE SEUL ENDROIT DU CODE QUI NOMME LES FOURNISSEURS. Un
// nouveau s'ajoute par une ligne ici, un fichier a cote, une ligne dans
// `payment_providers` et un dossier `<code>-webhook`. Ni le SQL, ni
// Flutter, ni `payments-checkout` ne changent.

import type { PaymentProvider } from './provider.ts';
import { orangeMoneyProvider } from './orange_money.ts';
import { paddleProvider } from './paddle.ts';
import { paypalProvider } from './paypal.ts';
import { stripeProvider } from './stripe.ts';

const ADAPTATEURS: readonly PaymentProvider[] = [
  orangeMoneyProvider,
  paddleProvider,
  paypalProvider,
  stripeProvider,
];

export const PROVIDERS: ReadonlyMap<string, PaymentProvider> = new Map(
  ADAPTATEURS.map((p) => [p.code, p]),
);

/**
 * L'adaptateur d'un code, ou `null`.
 *
 * `null` N'EST PAS UNE ERREUR DE PROGRAMMATION. `payment_providers` porte
 * des lignes sans adaptateur, `manual`, `bank_transfer`, et les
 * operateurs pas encore branches. Elles ne sont pas proposees au client,
 * mais la fonction doit savoir le dire plutot que de lever.
 */
export function providerFor(code: string): PaymentProvider | null {
  return PROVIDERS.get(code) ?? null;
}
