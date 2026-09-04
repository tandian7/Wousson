# ADR-014 — Le mot de passe se change sans ouvrir de session

**Statut** : acceptée
**Date** : 2026-09-04
**Remplace** : rien
**Liée à** : [ADR-004](ADR-004-acces-support-plateforme.md), [ADR-013](ADR-013-deploiement-cloudflare.md)

## Contexte

Le flux de réinitialisation livré par Supabase fonctionne ainsi : le lien
reçu par courriel est vérifié par GoTrue, qui **ouvre une session** au
porteur du lien. C'est cette session qui autorise ensuite `updateUser`.

Trois conséquences, constatées en production le 4 septembre 2026 :

1. **Le porteur du lien entre dans l'application.** Pas seulement dans un
   écran de mot de passe : dans le produit, avec tous les droits de son
   rôle, sans avoir jamais prouvé qu'il connaît un mot de passe. Quiconque
   accède à la boîte aux lettres accède au compte, et peut y travailler
   sans laisser la trace d'un changement de mot de passe.
2. **L'atterrissage dépend d'un réglage de tableau de bord.** Le lien
   renvoie vers l'URL demandée par le client, ou à défaut vers la Site URL.
   Une valeur absente déposait l'utilisateur à la racine, c'est-à-dire à son
   accueil — et l'y laissait sans issue, l'écran de changement accessible
   depuis un compte connecté exigeant l'ancien mot de passe, celui qu'on
   vient précisément d'oublier.
3. **Le jeton transite par le navigateur.** Il finit dans l'historique, dans
   les journaux du CDN, et dans tout ce qui observe une barre d'adresse.

Le premier point est le seul qui compte vraiment : les deux autres se
corrigent par du routage, et l'ont été. Une session ouverte par la simple
lecture d'un courriel reste, elle, une session.

## Décision

**Le changement de mot de passe se fait côté serveur, et n'ouvre aucune
session dans le navigateur.**

**La demande passe elle aussi par le serveur.** L'application appelle
`request-password-reset`, qui demande l'envoi à GoTrue. Elle n'appelle plus
`resetPasswordForEmail` du SDK Dart — voir la section suivante, qui explique
pourquoi ce détail décide de tout le reste.

Le modèle de courriel Supabase porte `{{ .TokenHash }}` dans une adresse qui
mène à `/reset-password` de l'application. La page ne vérifie rien
elle-même : elle transmet le jeton et le nouveau mot de passe à une Edge
Function, `reset-password`, qui

1. vérifie le jeton auprès de GoTrue, avec la clé publiable — la session qui
   en résulte reste dans la fonction et n'est jamais renvoyée ;
2. écrit le nouveau mot de passe avec la clé serveur, par l'API
   d'administration ;
3. **révoque toutes les sessions du compte**, y compris celle qu'elle vient
   d'obtenir ;
4. répond `{ ok: true }`, sans jeton, sans session, sans adresse.

L'utilisateur revient ensuite à l'écran de connexion et saisit le mot de
passe qu'il vient de choisir. C'est la preuve qu'il le connaît.

Ces deux fonctions sont les **seules** du projet à répondre à un appelant non
authentifié : c'est leur raison d'être — quelqu'un qui a oublié son mot de
passe n'a, par définition, pas de session. Elles sont donc déployées avec
`verify_jwt = false`, déclaré dans `config.toml` pour que ce ne soit jamais
un oubli de ligne de commande.

## Pourquoi la demande ne peut pas partir du client

C'est le point qui a fait échouer la première mise en production, et il ne
se devine pas à la lecture.

**Le SDK Dart est en flux PKCE.** `resetPasswordForEmail` ouvre un état de
flux et garde un `code_verifier` dans le navigateur qui a fait la demande ;
GoTrue range alors un jeton préfixé `pkce_`. Vérifier un tel jeton **exige**
ce `code_verifier`. Une Edge Function ne l'a pas et ne peut pas l'avoir :
elle n'est pas le navigateur.

Le jeton arrivait donc chez `reset-password`, qui le refusait — et l'écran
annonçait un lien expiré alors qu'il venait d'être émis.

**Le client JS, lui, est en flux implicite.** Le jeton rangé est un condensat
nu, que `verifyOtp` vérifie sans rien d'autre. La demande part donc de
`request-password-reset`, qui déclare `flowType: 'implicit'` explicitement
plutôt que de s'en remettre au défaut de la bibliothèque : une montée de
version qui basculerait ce défaut casserait le parcours sans qu'une seule
ligne du dépôt ait changé.

Cette fonction ne prend qu'une adresse et ne répond que `{ ok: true }`. Une
adresse inconnue et une adresse connue sont indistinguables : il n'y a rien à
énumérer. Seul le quota (429) se dit, parce que l'utilisateur doit savoir
qu'il n'aura pas de courriel avant un moment.

## Ce qui rend l'ouverture acceptable

* **Le jeton est la seule autorisation, et il est à usage unique.** GoTrue
  l'invalide à la première vérification. Le deviner suppose de deviner un
  condensat.
* **La fonction ne prend aucune adresse en entrée.** Elle ne peut donc pas
  servir à savoir si un compte existe : il n'y a rien à énumérer.
* **Elle ne rend jamais de session.** Une réponse volée ne vaut rien.
* **Elle révoque tout.** Un intrus déjà installé sur le compte est expulsé
  par le geste même de la reprise en main — c'est ce qu'un utilisateur croit
  faire en changeant son mot de passe.
* **La clé serveur ne quitte pas le serveur**, comme dans `invite-user`.
  L'interdit de CLAUDE.md porte sur le client, pas sur les Edge Functions.

## Conséquences

**L'ancien chemin disparaît de l'écran.** `NewPasswordScreen` ne s'appuie
plus sur une session quand un jeton est présent dans l'adresse. La retenue
posée par `passwordRecoveryProvider` reste : elle couvre les liens émis
avant le changement de modèle, et tout ce qui ouvrirait encore une session
de récupération.

**Le type du lien est vérifié avant que l'écran ne demande quoi que ce
soit.** `token_hash` seul ne suffit pas : GoTrue émet le même genre de
condensat pour une invitation, une confirmation ou un changement d'adresse.
L'adresse doit porter `type=recovery`, sans quoi l'écran annonce un lien
invalide plutôt que de demander un mot de passe pour se faire refuser
ensuite.

**Un réglage de tableau de bord conditionne le tout.** Le modèle de courriel
« Reset Password » doit porter `{{ .TokenHash }}`. Tant qu'il porte
`{{ .ConfirmationURL }}`, le lien continue d'ouvrir une session — le dépôt
ne peut pas le vérifier, et `docs/deploiement.md` le dit à l'endroit où on
le lit.

**Le compte est déconnecté partout après un changement.** C'est voulu, et
c'est un changement de comportement : quelqu'un qui réinitialise son mot de
passe depuis son téléphone devra se reconnecter sur son ordinateur.
