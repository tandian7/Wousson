// Lanceur des tests de base de donnees.
//
// Deroulement, entierement contenu dans une transaction annulee a la fin :
//
//   1. begin
//   2. application des migrations non encore poussees, si demande
//   3. insertion du jeu de donnees
//   4. execution des tests
//   5. rollback
//
// Rien n'est jamais ecrit dans la base. Les tests peuvent donc s'executer
// contre le projet reel sans y laisser de trace : pas d'organisation de
// test oubliee, pas d'utilisateur fantome, pas d'ecriture financiere.
//
// Usage :
//   node run.mjs                 tests contre le schema deja en place
//   node run.mjs --with-pending  applique d'abord les migrations locales
//                                non encore poussees, puis teste

import { readFileSync, readdirSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

import { connect, report } from './harness.mjs';
import { seed } from './fixtures.mjs';
import { run as runRlsTests } from './rls.test.mjs';
import { run as runParityTests } from './permission-parity.mjs';
import { run as runUsersTests } from './users-invitations.test.mjs';
import { run as runPlatformTests } from './platform-console.test.mjs';
import { run as runGuardTests } from './membership-guards.test.mjs';
import { run as runAuditTests } from './audit.test.mjs';
import { run as runMortalityCausesTests } from './mortality-causes.test.mjs';
import { run as runPeriodTests } from './period-tracking.test.mjs';
import { run as runTerrainWriteTests } from './terrain-writes.test.mjs';
import { run as runOperatorWriteTests } from './operator-writes.test.mjs';
import { run as runStorageTests } from './storage.test.mjs';
import { run as runAttachmentTests } from './justificatifs.test.mjs';
import { run as runContactTests } from './carnet.test.mjs';
import { run as runReminderTests } from './relance.test.mjs';
import { run as runWhatsappTests } from './whatsapp.test.mjs';
import { run as runAvatarTests } from './avatars.test.mjs';
import { run as runNotificationTests } from './notifications.test.mjs';
import { run as runTransferTests } from './transfers.test.mjs';
import { run as runCategoryTests } from './categories.test.mjs';
import { run as runSubscriptionGateTests } from './subscription-gate.test.mjs';
import { run as runSubscriptionPaymentTests } from './subscription-payments.test.mjs';
import { run as runStripeSubscriptionTests } from './subscription-stripe.test.mjs';
import { run as runOverpaymentTests } from './payment-overpayment.test.mjs';
import { run as runStockTests } from './stock-insuffisant.test.mjs';
import { run as runFeedPurchaseTests } from './achat-aliment.test.mjs';
import { run as runHomeLayoutTests } from './accueil-personnalisable.test.mjs';
import { run as runDocumentTests } from './document-numbering.test.mjs';
import { run as runDatedWriteTests } from './saisie-datee.test.mjs';
import { run as runClosureTests } from './cloture-mensuelle.test.mjs';
import { run as runHardeningTests } from './hardening.test.mjs';
import { run as runMemberRemovalTests } from './member-removal.test.mjs';
import { run as runDeletionTests } from './platform-deletion.test.mjs';
import { run as runUnicodeTests } from './unicode-francais.test.mjs';
import { run as runLanguageTests } from './langue-du-compte.test.mjs';
import { run as runDutyTests } from './blocs-de-gestes.test.mjs';
import { run as runSignupTests } from './inscription.test.mjs';
import { run as runPriceTests } from './prix-publies.test.mjs';
import { run as runDemoTests } from './retrait-demonstration.test.mjs';
import { run as runEffacementTests } from './effacement.test.mjs';
import { run as runArrivalTests } from './arrivage.test.mjs';
import { run as runDirectTests } from './direct.test.mjs';
import { run as runCurrencyTests } from './devise.test.mjs';
import { run as runDeletionRequestTests } from './suppression-demandee.test.mjs';
import { run as runAccountClosureTests } from './fermeture-de-compte.test.mjs';
import { run as runTrialFeedbackTests } from './retours-essai.test.mjs';
import { run as runGoodOrBrokenTests } from './oeufs-bons-ou-casses.test.mjs';
import { run as runPaddleAccessTests } from './paddle-acces.test.mjs';
import { run as runPaddleCheckoutTests } from './paddle-checkout.test.mjs';
import { run as runPaddleSettlementTests } from './paddle-reglement.test.mjs';
import { run as runAccesOffertTests } from './acces-offert.test.mjs';
import { run as runSupportWhatsappTests } from './support-whatsapp.test.mjs';
import { run as runWhatsappVoiceTests } from './whatsapp-vocal.test.mjs';

const here = dirname(fileURLToPath(import.meta.url));
const migrationsDir = join(here, '..', 'migrations');

const applyPending = process.argv.includes('--with-pending');

async function pendingMigrations(client) {
  const applied = await client.query(
    'select version from supabase_migrations.schema_migrations',
  );
  const known = new Set(applied.rows.map((r) => r.version));
  return readdirSync(migrationsDir)
    .filter((name) => name.endsWith('.sql'))
    .sort()
    .filter((name) => !known.has(name.split('_')[0]));
}

const client = await connect();
let failures = 1;

try {
  await client.query('begin');

  if (applyPending) {
    const pending = await pendingMigrations(client);
    if (pending.length === 0) {
      console.log('Aucune migration en attente.');
    } else {
      console.log(`Application de ${pending.length} migration(s) en attente :`);
      for (const name of pending) {
        process.stdout.write(`  ${name} ... `);
        await client.query(readFileSync(join(migrationsDir, name), 'utf8'));
        console.log('ok');
      }
    }
  }

  await seed(client);
  await runRlsTests(client);
  await runParityTests(client);
  await runUsersTests(client);
  await runPlatformTests(client);
  await runGuardTests(client);
  await runAuditTests(client);
  await runMortalityCausesTests(client);
  await runPeriodTests(client);
  await runTerrainWriteTests(client);
  await runOperatorWriteTests(client);
  await runStorageTests(client);
  await runAttachmentTests(client);
  await runContactTests(client);
  await runReminderTests(client);
  await runWhatsappTests(client);
  await runAvatarTests(client);
  await runNotificationTests(client);
  await runTransferTests(client);
  await runCategoryTests(client);
  await runSubscriptionGateTests(client);
  await runSubscriptionPaymentTests(client);
  await runStripeSubscriptionTests(client);
  await runOverpaymentTests(client);
  await runStockTests(client);
  await runFeedPurchaseTests(client);
  await runHomeLayoutTests(client);
  await runDocumentTests(client);
  await runDatedWriteTests(client);
  await runClosureTests(client);
  await runHardeningTests(client);
  await runLanguageTests(client);
  await runDutyTests(client);
  await runSignupTests(client);
  await runPriceTests(client);
  await runDemoTests(client);
  await runEffacementTests(client);
  await runArrivalTests(client);
  await runDirectTests(client);
  await runCurrencyTests(client);
  await runDeletionRequestTests(client);
  await runAccountClosureTests(client);
  await runTrialFeedbackTests(client);
  await runGoodOrBrokenTests(client);
  await runPaddleAccessTests(client);
  await runPaddleCheckoutTests(client);
  await runPaddleSettlementTests(client);
  await runAccesOffertTests(client);
  await runSupportWhatsappTests(client);
  await runWhatsappVoiceTests(client);

  // APRES LES NOTIFICATIONS, jamais avant : cette suite retire le second
  // gestionnaire de son organisation, et un compte sans appartenance ne
  // recoit plus rien.
  await runMemberRemovalTests(client);

  // EN DERNIER, et ce n est pas negociable : ces tests suppriment des
  // fixtures que les suites precedentes lisent. Tout est annule a la fin,
  // mais pas entre deux suites.
  await runDeletionTests(client);
  await runUnicodeTests(client);
  failures = report();
} catch (error) {
  console.error('\nErreur pendant les tests :');
  console.error(`  ${error.code ?? ''} ${error.message}`);
  if (error.where) console.error(`  ${error.where}`);
} finally {
  // Toujours annuler, y compris apres une erreur.
  await client.query('rollback');
  await client.end();
  console.log('\nTransaction annulee : la base est inchangee.');
}

process.exit(failures === 0 ? 0 : 1);
