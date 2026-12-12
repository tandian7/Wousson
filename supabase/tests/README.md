# Tests d'isolation RLS

Ces tests prouvent qu'un utilisateur d'une organisation n'atteint aucune
ligne d'une autre, quel que soit le chemin d'appel. C'est l'exigence de
`docs/database.md`, et c'est la seule qui, si elle tombe, tue le produit.

## Propriete centrale : rien n'est jamais ecrit

Tout se deroule dans une seule transaction, annulee a la fin, y compris
apres une erreur. Les tests peuvent donc tourner contre la base reelle
sans y laisser d'organisation de test, d'utilisateur fantome ni
d'ecriture financiere.

## Fidelite

L'usurpation d'identite reproduit exactement ce que fait PostgREST :

```sql
select set_config('request.jwt.claims', '{"sub":"...","role":"authenticated"}', true);
set local role authenticated;
```

`auth.uid()` lit ce reglage. Les politiques sont donc evaluees dans les
memes conditions qu'un appel reel de l'application, et non dans un
environnement approximatif.

## Lancer

```bash
cd supabase/tests
npm install

npm test                # contre le schema deja pousse
npm run test:pending    # applique d'abord les migrations locales non
                        # poussees, dans la transaction, puis teste
npm run test:mutations  # verifie que la suite est capable d'echouer
```

## `test:email-change`, la seule suite qui ecrit

```bash
npm run test:email-change
```

**Elle sort de la propriete centrale, et il n'y avait pas moyen de faire
autrement.** GoTrue ne participe pas aux transactions de PostgreSQL, et le
parcours consiste justement a regarder ce qu'il ecrit. La suite cree donc un
compte d'essai sur un domaine `.invalid` — reserve par le RFC 2606, aucun
message ne peut y partir — et le supprime dans un `finally`.

Ce qu'elle prouve, et que rien d'autre ne peut prouver : le jeton range par
GoTrue n'est pas prefixe `pkce_`, la confirmation ne rend aucune session,
l'adresse bascule sur le meme compte, aucun compte n'est cree, et la session
ouverte avant la demande survit. Voir
[ADR-017](../../docs/architecture/ADR-017-changement-d-adresse-sans-session.md).

**Elle exige les deux fonctions deployees.** Sans elles, tout repond 404 :

```bash
supabase functions deploy request-email-change
supabase functions deploy confirm-email-change
```

Le mot de passe vient de `supabase/.env`, jamais du code ni de la ligne
de commande.

## `test:pending`, ou valider avant de pousser

Les migrations non encore appliquees sont jouees **dans la transaction**,
puis annulees. On sait donc si une migration passe, et si les politiques
qu'elle installe tiennent, sans avoir rien modifie sur le serveur.

C'est ce qui permet de ne pousser qu'une fois la preuve faite.

**Une table verrouillée par la passe ne répond plus aux clients.** Un
`alter table` prend un verrou que la transaction garde jusqu'au rollback,
donc pendant toute la passe. Le 12 décembre 2026, une passe figée a tenu
`egg_collections` quarante minutes : plus aucune collecte en production.
Depuis, `test:pending` et `test:mutations` refusent de continuer si une
migration en attente verrouille une table existante de la production, et
nomment la table. Deux issues :

* jouer la passe contre la pile locale : `SUPABASE_DB_URL=... npm run test:pending` ;
* ou ajouter `-- --verrouiller-la-production`, en sachant que ces tables ne
  répondront plus pendant toute la passe. À faire hors des heures de saisie.

Chaque connexion de test est aussi coupée après deux minutes d'inactivité
en transaction, et une migration qui attend un verrou plus de cinq secondes
échoue au lieu de faire attendre les lectures derrière elle.

## `test:mutations`, ou tester les tests

Une suite qui ne peut pas echouer ne prouve rien. Ce script introduit
volontairement sept failles et exige que la suite les detecte :

| Faille injectee | Nature |
| --- | --- |
| `egg_collections` lisible par tous | fuite inter-organisations |
| Le statut du membre n'est plus verifie | suspension sans effet |
| `TRUNCATE` rendu a `authenticated` | destruction possible hors RLS |
| Le responsable peut declarer une mortalite | la base autorise ce que l'interface masque |
| Le responsable perd la creation de ferme | l'interface autorise ce que la base refuse |
| La contrainte de rejeu disparait | un reessai cree un doublon de collecte |
| Un agregat passe en `security definer` | tunnel multi-tenant en lecture |

Si l'une passait inapercue, la suite serait a reparer avant toute autre
chose.

**Le compteur est remis a zero avant chaque faille.** Le harnais accumule
ses resultats dans un module, partage par toutes les iterations : sans cette
remise a zero, la faille numero deux heriterait des echecs de la numero un et
passerait pour detectee sans l'etre. Le controleur cesserait de controler, en
silence -- exactement le defaut qu'il est cense empecher ailleurs.

**Toutes les migrations en attente sont appliquees**, et non un nombre fige.
Ce nombre etait code en dur a deux ; le jour ou trois migrations attendent,
la plus ancienne n'est pas appliquee et les mutations s'executent sur un
schema qui n'existe nulle part.

## Parite avec la couche permissions Flutter

`permission-parity.mjs` compare, role par role, ce que la matrice Dart
declare et ce que PostgreSQL autorise reellement.

Une divergence produit l'un de deux defauts, tous deux invisibles sans ce
controle :

* l'interface autorise, la base refuse : un bouton qui mene a une erreur ;
* l'interface masque, la base autorise : une fonction payee et inaccessible.

La matrice est lue dans `generated/permission_matrix.json`, ecrit par
`flutter test`. Ce fichier n'est pas versionne : lancer la suite Flutter
avant celle-ci.

```bash
cd apps/app && flutter test
cd ../../supabase/tests && npm test
```

Toute permission doit etre soit sondee, soit explicitement exemptee avec
sa raison dans `WITHOUT_PROBE`. Une permission ajoutee cote Dart sans
sonde ni exemption fait echouer le controle.

## Fichiers

| Fichier | Role |
| --- | --- |
| `connect.mjs` | Resolution de la connexion, lecture du mot de passe |
| `harness.mjs` | Transaction, usurpation d'identite, assertions |
| `fixtures.mjs` | Deux organisations concurrentes, tous les roles et statuts |
| `rls.test.mjs` | Les verifications d'isolation |
| `permission-parity.mjs` | Comparaison entre la matrice Flutter et les policies |
| `period-tracking.test.mjs` | Les agregats par periode : bornes, series vides, isolation |
| `audit.test.mjs` | Le journal survit a son sujet, et nul ne le reecrit |
| `mortality-causes.test.mjs` | Vocabulaire de terrain, par organisation |
| `users-invitations.test.mjs` | Invitations, jeton a usage unique |
| `platform-console.test.mjs` | Ouverture d'un client, frontiere de l'ADR-004 |
| `membership-guards.test.mjs` | Nul ne reduit son propre acces |
| `run.mjs` | Lanceur |
| `mutation-check.mjs` | Verification de la suite elle-meme |
| `e2e.mjs` | Authentification HTTP reelle, puis PostgREST |
| `email-change.mjs` | Changement d'adresse de bout en bout : GoTrue, les deux Edge Functions, la base |

*`sync-contract.mjs` a ete retire : il comparait le vocabulaire de la file
locale aux types PostgreSQL, et les deux cotes qu'il rapprochait n'existent
plus qu'a un seul. Voir
[ADR-008](../../docs/architecture/ADR-008-supabase-source-unique.md).*

## Ce que verifie `period-tracking.test.mjs`

Les agregats par periode sont l'endroit ou une erreur se voit le moins : ils
rendent toujours un nombre. Ces tests figent cinq proprietes.

1. **Une periode sans donnee existe et vaut zero.** Sauter les creux ferait
   disparaitre une chute de production au lieu de la montrer.
2. **Les bornes sont incluses des deux cotes**, identiques aux quatre
   dimensions. Quatre fonctions qui somment des tables differentes peuvent
   diverger sur ce qu'est « dans la periode ».
3. **Le taux de ponte n'est pas une moyenne de taux.** Moyenner donnerait un
   poids egal a un jour a 500 poules et a un jour a 50.
4. **RLS s'applique**, dans les deux sens. Ces fonctions sont en
   `security invoker` ; en `definer`, elles livreraient les chiffres d'un
   concurrent.
5. **Seules les ecritures confirmees entrent dans une marge.** Un brouillon
   qui compterait donnerait un resultat qui change quand quelqu'un ouvre un
   formulaire.

Raisonnement complet :
[ADR-010](../../docs/architecture/ADR-010-suivi-par-periode.md).

## Pourquoi pas `supabase test db`

La commande officielle execute pgTAP dans un conteneur Docker. Docker
n'est pas installe sur le poste de developpement, et la base de travail
est un projet heberge. Ce harnais parle directement a PostgreSQL par le
pooler, ce qui fonctionne dans les deux cas.

La connexion directe `db.<ref>.supabase.co` ne repond qu'en IPv6 : c'est
le pooler, en IPv4 et en mode session, qui est utilise.
