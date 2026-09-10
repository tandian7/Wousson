// Webhook PayPal.
//
// Voir `stripe-webhook/index.ts` : meme corps partage, autre adaptateur.
//
// PayPal ne pose pas de HMAC : l'adaptateur verifie la signature par un
// appel sortant a `/v1/notifications/verify-webhook-signature`. C'est plus
// lent, et c'est le seul moyen offert.

import { handleWebhook } from '../_shared/payments/webhook.ts';
import { paypalProvider } from '../_shared/payments/paypal.ts';

Deno.serve((request) => handleWebhook(paypalProvider, request));
