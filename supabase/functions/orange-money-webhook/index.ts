// Webhook Orange Money.
//
// Voir `stripe-webhook/index.ts` : meme corps partage, autre adaptateur.
//
// REMPLACE `mobile-money-webhook`, reste vide depuis l'origine. Un
// operateur non encore distingue se regle par `manual` en attendant son
// propre adaptateur ; un point d'entree generique aurait du deviner de qui
// venait la requete avant d'avoir verifie sa signature.

import { handleWebhook } from '../_shared/payments/webhook.ts';
import { orangeMoneyProvider } from '../_shared/payments/orange_money.ts';

Deno.serve((request) => handleWebhook(orangeMoneyProvider, request));
