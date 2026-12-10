// Verification des signatures de webhook.
//
// UN WEBHOOK NON SIGNE EST UNE PORTE OUVERTE SUR L'ABONNEMENT. Qui peut
// poster sur `orange-money-webhook` se prolonge gratuitement : ces
// fonctions tournent `verify_jwt = false`, un operateur telecom n'a pas
// de session Supabase, et la signature est donc la SEULE autorisation.

/**
 * Comparaison a temps constant.
 *
 * `a === b` sur des chaines s'arrete au premier caractere different. Le
 * temps de reponse revele alors combien de caracteres etaient justes, et
 * une signature se devine octet par octet. Le cout de la mesure est
 * elevé, il faut beaucoup de requetes, mais il est fini, et
 * l'alternative ne coute rien a ecrire.
 */
export function equalsConstantTime(a: string, b: string): boolean {
  const ab = new TextEncoder().encode(a);
  const bb = new TextEncoder().encode(b);
  // La longueur, elle, fuit : ce n'est pas un secret.
  if (ab.length !== bb.length) return false;

  let diff = 0;
  for (let i = 0; i < ab.length; i++) diff |= ab[i] ^ bb[i];
  return diff === 0;
}

/** HMAC-SHA256 de [payload] sous [secret], en hexadecimal minuscule. */
export async function hmacSha256Hex(
  secret: string,
  payload: string,
): Promise<string> {
  const key = await crypto.subtle.importKey(
    'raw',
    new TextEncoder().encode(secret),
    { name: 'HMAC', hash: 'SHA-256' },
    false,
    ['sign'],
  );
  const signature = await crypto.subtle.sign(
    'HMAC',
    key,
    new TextEncoder().encode(payload),
  );
  return [...new Uint8Array(signature)]
    .map((b) => b.toString(16).padStart(2, '0'))
    .join('');
}

/** Le meme, en base64 : c'est la forme que plusieurs operateurs emploient. */
export async function hmacSha256Base64(
  secret: string,
  payload: string,
): Promise<string> {
  const hex = await hmacSha256Hex(secret, payload);
  const bytes = new Uint8Array(
    hex.match(/.{2}/g)!.map((h) => parseInt(h, 16)),
  );
  return btoa(String.fromCharCode(...bytes));
}

/**
 * Signature Stripe : `t=<horodatage>,v1=<hmac>`.
 *
 * L'HORODATAGE FAIT PARTIE DE LA SIGNATURE, et sa verification aussi. Sans
 * la fenetre, une requete signee captee une fois se rejoue indefiniment ;
 * l'idempotence la rattraperait pour un evenement deja vu, mais pas pour
 * un evenement qu'on aurait choisi de retenir puis de relacher.
 */
export async function verifyStripeSignature(
  secret: string,
  header: string,
  body: string,
  toleranceSeconds = 300,
): Promise<boolean> {
  const parts = header.split(',').map((p) => {
    const i = p.indexOf('=');
    return [p.slice(0, i).trim(), p.slice(i + 1).trim()] as const;
  });

  const timestamp = parts.find(([cle]) => cle === 't')?.[1];
  // PLUSIEURS `v1` PENDANT UNE ROTATION DU SECRET : Stripe signe avec
  // l'ancien et le nouveau. Une seule qui correspond suffit.
  const signatures = parts.filter(([cle]) => cle === 'v1').map(([, v]) => v);
  if (!timestamp || signatures.length === 0) return false;

  const age = Math.abs(Date.now() / 1000 - Number(timestamp));
  if (!Number.isFinite(age) || age > toleranceSeconds) return false;

  const expected = await hmacSha256Hex(secret, `${timestamp}.${body}`);
  return signatures.some((v1) => equalsConstantTime(expected, v1));
}

/**
 * Signature Paddle : `Paddle-Signature: ts=1671552777;h1=…`. `h1` est le
 * HMAC SHA-256 de `ts:corps` avec le secret de la destination. Plusieurs
 * `h1` pendant une rotation du secret : une seule qui correspond suffit.
 * L'horodatage borne le rejeu ; l'index unique des événements fait le reste.
 */
export async function verifyPaddleSignature(
  secret: string,
  header: string,
  body: string,
  toleranceSeconds = 300,
): Promise<boolean> {
  const parts = header.split(';').map((p) => {
    const i = p.indexOf('=');
    return [p.slice(0, i).trim(), p.slice(i + 1).trim()] as const;
  });

  const timestamp = parts.find(([cle]) => cle === 'ts')?.[1];
  const signatures = parts.filter(([cle]) => cle === 'h1').map(([, v]) => v);
  if (!timestamp || !/^\d+$/.test(timestamp) || signatures.length === 0) return false;

  const age = Math.abs(Date.now() / 1000 - Number(timestamp));
  if (!Number.isFinite(age) || age > toleranceSeconds) return false;

  const expected = await hmacSha256Hex(secret, `${timestamp}:${body}`);
  return signatures.some((h1) => equalsConstantTime(expected, h1));
}
