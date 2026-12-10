# ADR-055 : le robot WhatsApp répond aux inconnus, et passe la main à l’équipe

* Statut : acceptée
* Date : 10 décembre 2026
* Amende : ADR-052

## Contexte

Le numéro WhatsApp de Wousson (+33 7 53 03 94 97) est désormais affiché sur
tout le site public comme numéro de contact. C’est aussi celui du robot de
saisie (ADR-052), relié à l’API Cloud : aucun humain ne lit ce qui y arrive.
Jusqu’ici, un numéro non relié recevait une seule phrase, « ce numéro n’est
relié à aucun compte ». Un prospect, un client qui cherche sa facture ou
quelqu’un qui veut un remboursement restait sans réponse.

## Décision

**Un assistant sans IA répond aux numéros non reliés.** Un menu numéroté (1
à 6) et des mots-clés : tarifs et essai, liaison du numéro, saisie par
WhatsApp, résiliation et remboursement, factures et paiement, parler à
l’équipe. Toutes les réponses partent dans la fenêtre de 24 heures ouverte
par la personne : jamais de modèle, aucun coût.

**Le comportement existant garde la priorité.** Le code de liaison, puis la
conversation guidée d’un membre relié. Un membre relié n’entre dans le
support que s’il écrit « aide », « help » ou « support » hors d’une saisie en
cours ; il en sort par « annuler » ou au bout de trente minutes.

**La logique est une fonction pure.** `matchSupport` reçoit le message et
l’état de la conversation, rend la réponse, le sujet reconnu et l’éventuelle
escalade. Les textes vivent dans un seul fichier. Un point d’extension,
`fallback`, recevra plus tard un modèle pour les messages non compris ; il
rend `null` aujourd’hui.

**Passer à l’équipe.** Le choix 6 marque la conversation « à traiter ». Le
robot se tait alors, sauf « 0 » ou « menu », jusqu’à ce que l’équipe clôture
ou que 48 heures passent sans message. L’équipe est prévenue par courriel à
contact@wousson.com, par l’API transactionnelle de Brevo (secret
`BREVO_API_KEY`), sans nouvelle dépendance. Sans clé, rien ne casse :
l’escalade reste visible dans l’écran de l’équipe.

**L’équipe Wousson lit et répond depuis l’application.** Un écran réservé à
l’administrateur plateforme liste les conversations, « à traiter » d’abord,
avec le nombre de messages non compris. Une réponse manuelle part par l’API
WhatsApp, par une fonction Edge qui vérifie le rôle, et seulement si le
dernier message reçu date de moins de 24 heures. Ce sont des échanges avec
des personnes, pas des données de ferme : l’ADR-004 n’est pas touchée.

### Ce qui est gardé

* `support_conversations` : empreinte SHA-256 du numéro, numéro masqué,
  membre s’il est relié, statut (`auto`, `a_traiter`, `clos`), dernier
  message reçu. Le numéro complet y est aussi, pour pouvoir répondre ; il
  n’est lisible que par la clé serveur, jamais par l’application ni par les
  journaux.
* `support_messages` : sens, texte, source (personne, robot, équipe), sujet
  reconnu, `null` quand rien ne correspond : c’est la liste des questions
  que le menu ne couvre pas.
* Un échange se supprime après 90 jours. La purge se fait à la réception
  des messages, avant de lire la conversation : celle d’une personne revenue
  après 90 jours se recrée vide. `pg_cron` a été retiré avec la démonstration.
* La fermeture d’un compte (ADR-039) emporte ses échanges de support :
  `user_id` est en `on delete cascade`. Un numéro jamais relié reste soumis
  à la seule purge à 90 jours.

### Garde-fous

* `SUPPORT_BOT_ENABLED=false` : une seule réponse fixe, et escalade directe.
* Trente réponses automatiques au plus par numéro et par 24 heures, puis
  silence et escalade.
* Une image, un son ou un document reçoit une phrase : le robot ne lit que
  le texte.
* Au-delà de 200 messages reçus d’une conversation en 24 heures, plus rien
  n’est enregistré ni répondu.
* Une réponse de l’équipe identique à celle enregistrée moins de dix
  secondes plus tôt ne repart pas.
* Le webhook répond toujours 200 à Meta ; une erreur se journalise, par son
  code et son message seuls, numéros masqués. D’un refus de Meta ou de
  Brevo, seuls le statut HTTP et le code d’erreur sont gardés.
* Le courriel d’escalade cite chaque message sur une ligne, 300 caractères
  au plus, et prévient qu’ils sont écrits par la personne, sans vérification.

## Conséquences

* WhatsApp devient aussi un canal de **support**, plus seulement de saisie.
  L’ADR-012 tient : les alertes n’y partent pas.
* Une fonction Edge de plus, `whatsapp-support-reply`, appelée avec la
  session de l’administrateur.
* Le courriel d’escalade contient les derniers messages : ils quittent
  Supabase vers la boîte de l’équipe.

## Vérifications

* `matchSupport` : chiffres, mots-clés avec ou sans accents, ordre de
  priorité 6, 4, 1, 5, 2, 3, message inconnu.
* Routage : le code de liaison passe avant le support ; silence en « à
  traiter » ; limite journalière ; robot désactivé.
* Base : aucun membre client ne lit les tables ; l’administrateur
  plateforme lit sans voir le numéro complet ; la purge efface ce qui a
  plus de 90 jours.
