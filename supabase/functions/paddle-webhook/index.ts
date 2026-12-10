// Webhook Paddle (ADR-054).
//
// Tout le corps est dans `_shared/payments/webhook.ts` : vérifier la
// signature, traduire, appeler la fonction SQL neutre, répondre vite.
//
// `verify_jwt = false` dans `config.toml` : Paddle n'a pas de session
// Supabase. La signature `Paddle-Signature` est la seule autorisation, et
// un secret absent produit un 503, jamais un passage.

import { handleWebhook } from '../_shared/payments/webhook.ts';
import { paddleProvider } from '../_shared/payments/paddle.ts';

Deno.serve((request) => handleWebhook(paddleProvider, request));
