// Ce que Meta envoie et ce qu'on lui renvoie (ADR-052).
//
// Le seul fichier qui connaît le format de la Cloud API. La conversation,
// elle, ne voit que des `Inbound` et produit des `Outbound`.

import { equalsConstantTime, hmacSha256Hex } from '../signature.ts';

/** Un message reçu, réduit à ce que la conversation utilise. */
export type Inbound = {
  wamid: string;
  /** Format international, avec le `+`. */
  phone: string;
  /** Texte tapé, ou titre du bouton / de la ligne choisie. */
  text: string;
  /** Identifiant du bouton ou de la ligne choisie, s'il y en a un. */
  choice?: string;
};

export type Choice = { id: string; title: string };

/** Ce que Wousson répond. Boutons : trois au plus ; liste : dix au plus. */
export type Outbound =
  | { kind: 'text'; body: string }
  | { kind: 'buttons'; body: string; buttons: Choice[] }
  | { kind: 'list'; body: string; button: string; rows: Choice[] };

/** `X-Hub-Signature-256: sha256=<hex>` sur le corps brut, clé = secret de l'app. */
export async function hasValidSignature(
  rawBody: string,
  header: string | null,
  appSecret: string,
): Promise<boolean> {
  if (!header?.startsWith('sha256=')) return false;
  const expected = await hmacSha256Hex(appSecret, rawBody);
  return equalsConstantTime(header.slice('sha256='.length), expected);
}

/** Ce que porte un webhook, pour le journal : champs, messages, statuts. */
export function describePayload(payload: unknown): { fields: string[]; messages: number; statuses: number } {
  const fields = new Set<string>();
  let messages = 0;
  let statuses = 0;
  for (const entry of (payload as { entry?: unknown[] })?.entry ?? []) {
    for (const change of (entry as { changes?: unknown[] })?.changes ?? []) {
      const c = change as { field?: unknown; value?: { messages?: unknown[]; statuses?: unknown[] } };
      fields.add(typeof c?.field === 'string' ? c.field : '?');
      messages += c?.value?.messages?.length ?? 0;
      statuses += c?.value?.statuses?.length ?? 0;
    }
  }
  return { fields: [...fields], messages, statuses };
}

/** `+33612345678` devient `+33•••••••78` : assez pour se reconnaître, pas pour appeler. */
export function maskPhone(phone: string): string {
  if (phone.length <= 5) return '•••';
  return `${phone.slice(0, 3)}${'•'.repeat(phone.length - 5)}${phone.slice(-2)}`;
}

/** Les messages d'un webhook. Les statuts de livraison sont ignorés. */
export function parseInbound(payload: unknown): Inbound[] {
  const out: Inbound[] = [];
  const entries = (payload as { entry?: unknown[] })?.entry ?? [];
  for (const entry of entries) {
    const changes = (entry as { changes?: unknown[] })?.changes ?? [];
    for (const change of changes) {
      const messages =
        (change as { value?: { messages?: unknown[] } })?.value?.messages ?? [];
      for (const raw of messages) {
        const m = raw as Record<string, any>;
        if (typeof m?.id !== 'string' || typeof m?.from !== 'string') continue;
        const phone = `+${m.from.replace(/\D/g, '')}`;
        if (m.type === 'text') {
          out.push({ wamid: m.id, phone, text: String(m.text?.body ?? '') });
        } else if (m.type === 'interactive') {
          const reply = m.interactive?.button_reply ?? m.interactive?.list_reply;
          if (reply?.id) {
            out.push({
              wamid: m.id,
              phone,
              text: String(reply.title ?? ''),
              choice: String(reply.id),
            });
          }
        } else {
          // Image, audio, position… : la conversation dira qu'elle ne lit que
          // le texte et les boutons.
          out.push({ wamid: m.id, phone, text: '', choice: '__unsupported' });
        }
      }
    }
  }
  return out;
}

const cut = (s: string, n: number) => (s.length <= n ? s : `${s.slice(0, n - 1)}…`);

/** Le corps JSON d'un envoi par la Cloud API. */
export function toCloudApi(phone: string, message: Outbound): Record<string, unknown> {
  const to = phone.replace(/^\+/, '');
  const base = { messaging_product: 'whatsapp', recipient_type: 'individual', to };
  switch (message.kind) {
    case 'text':
      return { ...base, type: 'text', text: { body: message.body } };
    case 'buttons':
      return {
        ...base,
        type: 'interactive',
        interactive: {
          type: 'button',
          body: { text: cut(message.body, 1024) },
          action: {
            buttons: message.buttons.slice(0, 3).map((b) => ({
              type: 'reply',
              reply: { id: b.id, title: cut(b.title, 20) },
            })),
          },
        },
      };
    case 'list':
      return {
        ...base,
        type: 'interactive',
        interactive: {
          type: 'list',
          body: { text: cut(message.body, 4096) },
          action: {
            button: cut(message.button, 20),
            sections: [
              {
                rows: message.rows.slice(0, 10).map((r) => ({
                  id: r.id,
                  title: cut(r.title, 24),
                })),
              },
            ],
          },
        },
      };
  }
}
