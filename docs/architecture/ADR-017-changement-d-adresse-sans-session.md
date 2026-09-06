# ADR-017 — Le changement d'adresse se confirme sans ouvrir de session

**Statut** : acceptée
**Date** : 2026-09-06
**Remplace** : rien
**Liée à** : [ADR-014](ADR-014-reinitialisation-sans-session.md)

## Contexte

Le changement d'adresse de connexion était le dernier parcours de courriel
encore construit sur le flux livré par Supabase. Il ne fonctionnait pas.

État réel du compte concerné, lu en base le 6 septembre 2026 :

```
email                       lansana6c@gmail.com
email_change                etudiantguineen98@gmail.com
email_change_confirm_status 1
email_change_token_new      ''            (consommé)
email_change_token_current  'pkce_...'    (toujours en attente)
```

L'utilisateur avait ouvert le lien reçu. L'application lui avait ouvert une
session. Son adresse de connexion n'avait pas bougé. Trois causes, toutes
mesurables sur ces cinq lignes :

1. **Le SDK Dart pose un défi PKCE.** `updateUser(UserAttributes(email:))`
   joint `code_challenge` à la requête ; GoTrue range alors des jetons
   préfixés `pkce_`. Un tel jeton ne se vérifie qu'avec le `code_verifier`,
   qui vit dans le navigateur ayant fait la demande. Aucun serveur ne peut
   le vérifier — c'est exactement ce que l'[ADR-014](ADR-014-reinitialisation-sans-session.md)
   avait déjà rencontré sur la réinitialisation.
2. **Le modèle de courriel portait `{{ .ConfirmationURL }}`.** Cette adresse
   fait vérifier le jeton **par le navigateur**, qui repart avec un `code`,
   l'échange, et **ouvre une session**. C'est ce que l'utilisateur voyait :
   il cliquait sur une confirmation, il obtenait une connexion. Ouvrir le
   lien depuis un autre appareil que celui de la demande ne marche pas du
   tout : le `code_verifier` n'y est pas.
3. **« Secure email change » est actif sur le projet hébergé.** GoTrue exige
   alors **deux** confirmations, une par boîte. `config.toml` demande le
   contraire depuis toujours, `docs/deploiement.md` aussi, et le réglage
   n'avait jamais été posé dans le tableau de bord. Le dépôt ne pouvait pas
   le voir : `email_change_confirm_status = 1` est la seule trace, et elle
   est en base.

La conséquence combinée est celle qui coûte : l'écran annonçait une
confirmation, l'utilisateur en faisait une, et le compte restait sur
l'ancienne adresse sans que rien ne dise pourquoi.

## Décision

**La demande et la confirmation passent toutes deux par le serveur. Le
navigateur ne vérifie plus rien, et le lien n'ouvre plus de session.**

C'est la forme de l'ADR-014, appliquée au second parcours de courriel.

### La demande : `request-email-change`

L'application n'appelle plus `updateUser` avec une adresse. Elle appelle une
Edge Function, qui exige un JWT — le demandeur est connecté, par définition.
La fonction :

1. identifie l'appelant par son jeton, jamais par une adresse reçue ;
2. **vérifie le mot de passe actuel côté serveur**, par un `grant_type=password`
   sur l'adresse courante du compte, puis révoque immédiatement la session
   que cette vérification produit ;
3. demande le changement à GoTrue par `PUT /auth/v1/user`, avec le jeton de
   l'appelant et **sans `code_challenge`** — le jeton rangé est donc un
   condensat nu, vérifiable par un serveur ;
4. répond l'adresse en attente, ou une catégorie d'échec.

Le point 2 remplace la re-authentification que l'écran faisait lui-même.
`ProfileRepository.verifyPassword` ouvrait une vraie session pour vérifier un
mot de passe : les jetons de l'appareil étaient remplacés à chaque tentative,
y compris à chaque tentative ratée. La preuve est la même, elle ne dérange
plus la session en cours.

### La confirmation : `confirm-email-change`

Le modèle de courriel mène à `/confirm-email?token_hash=...&type=email_change`.
L'écran ne vérifie rien : il transmet le jeton à une Edge Function, qui

1. vérifie le jeton avec la clé publiable, en flux **implicite** ;
2. garde pour elle la session qui en résulte, et la révoque ;
3. répond `{ ok: true }` et l'adresse désormais effective.

Cette fonction répond **sans JWT**, et c'est nécessaire : le lien s'ouvre
dans la boîte de la nouvelle adresse, souvent sur un autre appareil que celui
de la demande. Le jeton est la seule autorisation — même raisonnement que
`reset-password`, mêmes propriétés : usage unique, aucune adresse en entrée,
aucune session en sortie.

### La double confirmation cesse d'être un piège

`{{ .TokenHash }}` vaut, dans chaque courriel, le jeton **de son
destinataire**. Le même modèle sert donc les deux messages, et les deux liens
mènent à la même fonction. Le parcours fonctionne que « Secure email change »
soit actif ou non :

* désactivé — un courriel, un lien, l'adresse change ;
* activé — deux courriels ; le premier lien confirme sa moitié, l'écran dit
  qu'un second attend dans l'autre boîte, le second termine.

**GoTrue distingue les deux cas d'une façon exploitable** : après une
confirmation isolée, `verifyOtp` répond 200 **sans session et sans erreur**.
La fonction en fait un code à part, `pending_other_confirmation`, et l'écran
en fait une phrase. C'est la moitié manquante qui devient visible, au lieu
d'un silence.

Le réglage reste demandé dans `docs/deploiement.md` : une confirmation vaut
mieux que deux. Mais le produit ne casse plus quand il n'est pas posé.

## Conséquences

**Aucun lien de courriel du produit n'ouvre plus de session**, sauf
l'invitation — où c'est le but, le compte n'existant pas encore.

**`updateUser` avec une adresse devient un interdit**, comme
`resetPasswordForEmail` l'est depuis l'ADR-014. Un test parcourt `lib/` et
échoue si l'appel réapparaît : le jeton PKCE qu'il fait ranger casserait le
parcours sans qu'aucune ligne visible ait changé.

**Deux réglages de tableau de bord conditionnent le parcours.** Le modèle
« Change Email Address » doit porter `{{ .TokenHash }}`, et
`/confirm-email` doit être dans les redirections autorisées. Tant que le
modèle porte `{{ .ConfirmationURL }}`, le lien continue d'ouvrir une session
— le dépôt ne peut rien y faire, et `docs/deploiement.md` le dit à l'endroit
où on le lit.

**Les modèles vivent maintenant dans le dépôt** pour le poste de
développement (`supabase/templates/`). `supabase start` reproduit donc le
courriel de production au lieu du modèle par défaut, et la divergence qui a
coûté ce bogue se voit en local.

**Les demandes déjà parties sont perdues.** Un changement laissé à mi-chemin
porte un `email_change_token_current` préfixé `pkce_`, que la nouvelle
fonction ne peut pas vérifier. Il faut refaire la demande : elle régénère les
deux jetons, sans préfixe.

**Le parcours se suit au journal.** Chaque étape — demande, envoi, clic,
vérification, compte identifié, écriture, confirmation — écrit une ligne dans
le journal de la fonction, et côté client dans les compilations de
développement seulement. Les adresses y sont masquées.
