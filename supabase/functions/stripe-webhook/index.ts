// Webhook Stripe.
//
// Tout le corps est dans `_shared/payments/webhook.ts` : verifier la
// signature, traduire, appeler la fonction SQL neutre, repondre vite.
// Ce qui est propre a Stripe est dans son adaptateur. Il ne reste ici que
// le branchement.
//
// `verify_jwt = false` dans `config.toml` : Stripe n'a pas de session
// Supabase. La signature `stripe-signature` est donc la seule
// autorisation, et son absence produit un 503, jamais un passage.

import { handleWebhook } from '../_shared/payments/webhook.ts';
import { stripeProvider } from '../_shared/payments/stripe.ts';

Deno.serve((request) => handleWebhook(stripeProvider, request));
