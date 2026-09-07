// Montants et devises.
//
// LE GNF N'A PAS DE CENTIME, l'euro en a cent. Un montant nu ne veut donc
// rien dire : 150000 vaut cent cinquante mille francs guineens, et mille
// cinq cents euros. Stripe raisonne en plus petite unite, PayPal en unite
// principale avec deux decimales. La conversion vit ici, une fois.

/**
 * Devises sans subdivision.
 *
 * Liste volontairement courte : celles que le produit peut rencontrer.
 * Une devise absente est traitee comme ayant deux decimales, ce qui est le
 * cas de la quasi-totalite des autres.
 */
const SANS_DECIMALE = new Set([
  'GNF', // Guinee
  'XOF', // UEMOA
  'XAF', // CEMAC
  'JPY',
  'KRW',
  'RWF',
  'UGX',
  'VND',
  'CLP',
  'ISK',
  'PYG',
  'KMF',
  'DJF',
  'BIF',
  'VUV',
  'MGA', // en pratique traitee comme entiere par les processeurs
]);

export function decimals(currency: string): number {
  return SANS_DECIMALE.has(currency.toUpperCase()) ? 0 : 2;
}

/** Vers la plus petite unite : ce que Stripe attend. */
export function toMinorUnits(amount: number, currency: string): number {
  return Math.round(amount * 10 ** decimals(currency));
}

/** Depuis la plus petite unite : ce que Stripe renvoie. */
export function fromMinorUnits(minor: number, currency: string): number {
  return minor / 10 ** decimals(currency);
}

/** Unite principale, en chaine : ce que PayPal attend. */
export function toDecimalString(amount: number, currency: string): string {
  return amount.toFixed(decimals(currency));
}
