# ADR-052 : Saisir par WhatsApp

**Statut** : acceptée
**Date** : 2026-12-06
**Liée à** : [ADR-002](ADR-002-multi-tenancy-rls.md), [ADR-012](ADR-012-alertes-calculees-a-la-demande.md), [ADR-019](ADR-019-fournisseurs-de-paiement-interchangeables.md), [ADR-022](ADR-022-deux-langues-francais-et-anglais.md), [ADR-027](ADR-027-le-responsable-distribue-les-gestes.md), [ADR-050](ADR-050-la-relance-part-du-telephone.md)

## Contexte

Sur le terrain, le gestionnaire a WhatsApp ouvert toute la journée. Ouvrir
l’application, attendre le chargement et trouver l’écran pour taper deux
nombres reste un frein, surtout sur un téléphone d’entrée de gamme ou avec
un réseau faible. Un message WhatsApp, lui, part dès que le réseau revient.

Jusqu’ici, tout entre par l’application et Supabase Auth. Saisir par
WhatsApp ouvre un second point d’entrée, où personne n’a de session :
c’est le numéro de téléphone qui identifie la personne.

### Ce que dit Meta (documentation officielle, lue le 2026-12-06)

* **Sans vérification d’entreprise, la Cloud API fonctionne**, avec deux
  numéros au plus et une limite de 250 destinataires par 24 heures pour les
  messages *que l’entreprise initie*. Les réponses dans la fenêtre de 24 heures
  ouverte par l’utilisateur n’entrent pas dans cette limite.
* **Facturation au message livré.** Depuis le 1er octobre 2026, les réponses
  dans la fenêtre sont gratuites jusqu’à 1 000 par numéro et par mois, puis
  payantes. Sans moyen de paiement enregistré chez Meta, les réponses au-delà
  ne sont plus livrées.
* **Boutons et listes** s’envoient dans la fenêtre sans modèle : trois boutons
  au plus, une liste de dix lignes au plus.
* Les pièces exigées pour la vérification d’entreprise ne figurent pas sur
  les pages développeurs. À vérifier avant de dépasser 250 contacts initiés
  par jour, ce dont ce chantier n’a pas besoin.

## Décision

### Wousson ne parle que si on lui parle

**Toute conversation commence par un message de l’utilisateur.** Wousson
répond dans la fenêtre de 24 heures, sans modèle et sans message initié. La
limite de 250 ne s’applique pas, et aucune vérification d’entreprise n’est
nécessaire pour démarrer.

Un seul numéro WhatsApp Wousson, pour toutes les organisations. C’est le
numéro de l’expéditeur qui désigne le membre.

### Un numéro se relie par l’utilisateur lui-même

1. Dans l’application, le membre ouvre « Saisir par WhatsApp ». L’écran
   affiche un code de huit caractères, valable 15 minutes, et un bouton qui
   ouvre WhatsApp vers le numéro Wousson, code prérempli. Prérempli, il n’a
   pas à être court : huit caractères parmi trente-deux ne se devinent pas.
   Un numéro qui échoue cinq fois en une heure est refusé pendant une heure.
2. Le membre envoie le message. Le webhook reçoit le code avec le numéro de
   l’expéditeur, que Meta garantit. Le numéro est relié au membre.

Le code part de l’application connectée et revient par WhatsApp : la
possession du compte et celle du numéro sont prouvées toutes les deux, sans
modèle d’authentification ni message initié. Un numéro ne se relie qu’à un
seul membre. Le membre le délie depuis l’application ; le responsable aussi,
pour un membre de son organisation. Un membre suspendu ou retiré ne saisit
plus rien, quel que soit son numéro.

### Une conversation guidée, confirmée avant d’écrire

**Wousson propose, l’utilisateur choisit.** Au premier message, une liste des
gestes que ses blocs lui ouvrent (ADR-027) : collecte, mortalité, sortie
d’aliment, vente, dépense. Puis la ferme, s’il en a plusieurs. Puis une
question par champ, avec des boutons quand les choix sont courts.

**Rien ne s’écrit sans « Confirmer ».** Le récapitulatif reprend chaque champ
(« Ferme A, aujourd’hui : 28 alvéoles et 15 œufs, 3 cassés »). Seul le bouton
Confirmer écrit en base. « Annuler » efface le brouillon.

**Une conversation laissée en plan expire après 30 minutes.** Son brouillon
disparaît sans rien écrire, et le message suivant repart du menu.

**La réponse dit ce que la base a dit.** Si PostgreSQL refuse (collecte déjà
saisie ce jour-là, stock insuffisant, mois clos, abonnement expiré), le
message levé, déjà en français (`user_message.dart`), part tel quel dans
WhatsApp. Une saisie refusée ne passe jamais pour enregistrée.

### La saisie passe par les mêmes portes que l’application

C’est la décision qui porte la sécurité.

**La fonction Edge agit au nom du membre, pas au-dessus de lui.** Pour
écrire, elle ouvre une transaction sur PostgreSQL, endosse le rôle
`authenticated` et l’identité du membre (`request.jwt.claims`), puis appelle
les mêmes fonctions et insère dans les mêmes tables que l’application. RLS,
blocs, fermes, abonnement, clôture, audit s’appliquent sans une ligne de
contrôle en double. C’est ce que font déjà les tests base (`asUser`).

L’autre voie, des fonctions `whatsapp_*` en `security definer` qui
revérifieraient les droits, dupliquerait chaque règle et finirait par en
oublier une. Elle est écartée.

Seule la lecture de la table de liaison (quel membre derrière ce numéro) se
fait avec la clé serveur, avant d’endosser l’identité.

### Idempotence et rejeu

* **Meta peut livrer deux fois le même message.** L’identifiant du message
  (`wamid`) est gardé ; un message déjà traité est ignoré.
* **Le bouton Confirmer porte l’identifiant de la conversation**, qui sert
  d’`operation_id`. Un double appui ou un rejeu ne crée pas deux collectes.
* **Deux appareils** (l’application et WhatsApp) qui saisissent la même
  collecte : la contrainte « une collecte par jour et par ferme » refuse la
  seconde, et WhatsApp le dit.

### Ce qui vit en base

* `whatsapp_links` : numéro, membre, organisation, date de liaison.
* `whatsapp_link_codes` : code, membre, expiration. Usage unique.
* `whatsapp_conversations` : numéro, étape, brouillon, expiration.
* `whatsapp_inbound` : identifiants de messages déjà traités.

Aucune de ces tables n’est lisible par un autre membre que celui qu’elle
concerne, sauf la liste des numéros reliés, que le responsable voit pour son
organisation. Le texte des messages n’est pas conservé au-delà du brouillon.

### Secrets

Le jeton d’accès Meta, le secret de l’application (signature
`X-Hub-Signature-256` de chaque webhook) et le jeton de vérification vivent
dans les secrets des fonctions Edge, jamais sur GitHub ni dans le client.
Un webhook dont la signature ne correspond pas est rejeté sans être lu.

### Amendement du 10 décembre 2026 : les gestes arrivent en trois temps

1. Collecte, mortalité, sortie d’aliment. Le bloc Collecte ouvre les deux
   premières, le bloc Stocks la troisième. Un seul geste ouvert : pas de menu.
2. Dépense, y compris l’achat d’aliment avec sa quantité, qui entre en stock
   (ADR-036) ; vente d’œufs, comptant ou à crédit, le client choisi dans le
   carnet (ADR-049). La vente de réforme reste dans l’application.
3. Le récapitulatif à la demande, qui fait de WhatsApp un canal de lecture :
   il demande sa propre ADR.

**Une liste montre les neuf choix les plus utilisés, puis « Autre »**, qui
fait taper le nom ; sans accent ni majuscule, son début suffit s’il ne
désigne qu’un choix. Les causes se classent sur l’année, les aliments sur
trois mois. La mortalité ajoute « Sans cause ».

**Comme l’application, la conversation plafonne** : pas plus de mortes que
l’effectif du jour, pas plus d’aliment que le stock. Pour l’aliment, PostgreSQL
refuse aussi (ADR-034). Pour la mortalité, aucune garde en base ne l’impose
encore : un appel direct à l’API peut l’écrire, depuis l’application comme
d’ici.

## Conséquences

* L’ADR-012 reste vraie pour les alertes : elles ne partent pas par
  WhatsApp. WhatsApp devient un canal de **saisie**, et rien d’autre.
* Le justificatif d’une dépense (photo) n’entre pas par WhatsApp dans ce
  premier temps : il s’ajoute depuis l’application (ADR-048).
* Une fonction Edge tient désormais une connexion PostgreSQL directe, en plus
  de l’API. C’est une dépendance Deno de plus (`postgres`).
* Coût : chaque saisie compte quatre à six réponses. Les 1 000 réponses
  gratuites du mois couvrent environ 200 saisies par numéro Wousson ; au-delà,
  Meta facture, et un moyen de paiement doit être enregistré chez Meta.
* Le français et l’anglais suivent la langue du compte (ADR-022).

## Vérifications

Tests base, en endossant l’identité comme le fera la fonction :

* Un numéro relié saisit ce que ses blocs et ses fermes lui ouvrent, et
  rien d’autre ; un membre suspendu ne saisit rien.
* Un code expiré ou déjà utilisé ne relie rien ; un numéro ne se relie pas à
  deux membres.
* Un `wamid` déjà traité ne produit aucune écriture.
* Le même `operation_id` confirmé deux fois n’écrit qu’une ligne.

Fonction Edge :

* Une signature invalide est rejetée.
* Une conversation expirée n’écrit rien.
* Un refus de PostgreSQL revient en clair dans la réponse WhatsApp.
