// Ce qu’une erreur peut laisser dans un journal.
//
// Les `details` et `hint` de PostgREST ou PostgreSQL citent la ligne
// refusée : un numéro, un texte de message. Seuls `code` et `message`
// passent, et le message perd toute suite de chiffres assez longue pour
// être un numéro.

import { maskPhone } from './meta.ts';

const LONG_NUMBER = /\+?\d{8,}/g;
const MAX = 300;

function scrub(text: string): string {
  return text.replace(LONG_NUMBER, (n) => maskPhone(n)).slice(0, MAX);
}

function scalar(value: unknown): string | undefined {
  if (typeof value === 'number') return String(value);
  if (typeof value === 'string' && value.length > 0) return scrub(value.slice(0, 64));
  return undefined;
}

export type SafeError = { code?: string; message: string };

export function safeError(error: unknown): SafeError {
  if (error instanceof Error || (typeof error === 'object' && error !== null)) {
    const e = error as { code?: unknown; message?: unknown };
    const code = scalar(e.code);
    const message = typeof e.message === 'string' ? scrub(e.message) : 'erreur sans message';
    return code ? { code, message } : { message };
  }
  return { message: typeof error === 'string' ? scrub(error) : 'erreur sans message' };
}

export type ProviderError = { http: number; code?: string; type?: string };

/**
 * Le refus d’un fournisseur (Meta, Brevo) : le statut HTTP, et le code et le
 * type de l’erreur s’il les donne en JSON. Rien d’autre du corps.
 */
export function providerError(status: number, body: string): ProviderError {
  const out: ProviderError = { http: status };
  let parsed: unknown;
  try {
    parsed = JSON.parse(body);
  } catch {
    return out;
  }
  if (typeof parsed !== 'object' || parsed === null) return out;
  const root = parsed as { error?: unknown; code?: unknown; type?: unknown };
  const source = typeof root.error === 'object' && root.error !== null ? (root.error as typeof root) : root;
  const code = scalar(source.code);
  const type = scalar(source.type);
  if (code) out.code = code;
  if (type) out.type = type;
  return out;
}
