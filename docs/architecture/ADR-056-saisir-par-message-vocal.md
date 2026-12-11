# ADR-056 : Saisir par message vocal

**Statut** : acceptée
**Date** : 2026-12-10
**Liée à** : [ADR-015](ADR-015-saisie-sans-limite-vers-le-passe.md), [ADR-021](ADR-021-le-cheptel-se-compte-en-deux-categories.md), [ADR-022](ADR-022-deux-langues-francais-et-anglais.md), [ADR-047](ADR-047-la-collecte-deduit-la-ration.md), [ADR-052](ADR-052-saisir-par-whatsapp.md), [ADR-053](ADR-053-un-oeuf-est-bon-ou-casse.md)
**Prolonge** : [ADR-052](ADR-052-saisir-par-whatsapp.md), qui ne lisait que le texte et les boutons

## Contexte

Sur le terrain, le gestionnaire a souvent les mains prises, et beaucoup
d’éleveurs parlent plus volontiers qu’ils n’écrivent. Le message vocal est
le geste naturel de WhatsApp : « Bonjour, aujourd’hui on a eu 240 œufs,
5 cassés, 30 alvéoles. »

Jusqu’ici, un vocal reçoit « Je ne lis que le texte et les boutons ». La
conversation guidée (ADR-052) demande, elle, quatre ou cinq échanges pour
une collecte. Une phrase dite ou tapée d’un trait devrait suffire, à
condition que rien ne s’écrive sans que l’éleveur ait relu ce que Wousson a
compris.

## Décision

### Le vocal accepté, jamais gardé

* **Seul un numéro relié** (ADR-052) voit son vocal traité. Un numéro
  inconnu reçoit la réponse actuelle, sans téléchargement.
* **Un vocal de plus d’une minute ou de plus de 2 Mo est refusé** : « Votre
  message est trop long, envoyez un vocal de moins d’une minute. » La taille
  se lit avant de télécharger ; la durée se lit dans l’en-tête Ogg Opus,
  sans décoder.
* **Téléchargé par l’API Graph** : `GET /{media_id}` donne l’adresse, puis
  l’adresse se lit avec le même jeton que les envois. Formats acceptés :
  ceux que Whisper lit (Ogg Opus des vocaux WhatsApp, MP3, M4A, WAV, WebM).
  Le jeton ne part qu’en HTTPS vers un hôte Meta (`graph.facebook.com`,
  `lookaside.fbsbx.com`, `*.fbcdn.net`, `*.fbsbx.com`, `*.whatsapp.net`) ;
  une redirection est un échec. Le téléchargement est borné à 2 Mo, lus en
  flux, et à 10 secondes par appel.
* **Traité en mémoire, jamais stocké** : ni Storage, ni base, ni journal.
  Seule la transcription vit, le temps de l’attente (30 minutes au plus).

### La transcription, derrière une interface

`transcribe(audio, mime)` rend un texte ou lève `TranscriptionFailed`. Le
reste du code ne connaît aucun fournisseur.

* Par défaut, OpenAI `whisper-1`, langue `fr`, secret `STT_API_KEY`.
* `STT_PROVIDER=groq` choisit un fournisseur compatible : même API, autre
  adresse, modèle `whisper-large-v3`. Un autre fournisseur s’ajoute par une
  ligne. **Le choisir en production demande d’abord de le nommer dans la
  politique de confidentialité.**
* **20 secondes au plus.** Un échec, un délai dépassé ou un texte vide
  répondent : « Je n’ai pas réussi à écouter votre message. Réessayez ou
  envoyez la saisie par écrit. »
* **`VOICE_INPUT_ENABLED` coupe tout.** Sans `true`, ou sans clé, un vocal
  reçoit une réponse qui invite à écrire. Rien n’est téléchargé.
* **20 vocaux au plus par numéro et par 24 heures.** Chaque vocal
  laisse une ligne sans contenu dans `whatsapp_voice_usage`. Un verrou sur
  le numéro empêche deux vocaux simultanés de franchir ensemble la limite.
  Le quota se prend avant le téléchargement : un vocal refusé ensuite (trop
  long, format inconnu, transcription en échec) compte.

**L’audio part chez un sous-traitant.** La politique de confidentialité du
site public le dira avant l’ouverture : le fournisseur de transcription, ce
qu’il reçoit (la voix, sans le numéro ni le nom), et qu’il ne la garde pas
au-delà de ce que son contrat prévoit.

### Un analyseur à règles, pour la voix et le texte

Un seul analyseur (`parse-ponte.ts`), sans modèle de langage : prévisible,
testable, gratuit. Il normalise (minuscules, sans accents, « œ » en « oe »,
pluriels tolérés), ignore les mots parasites (bonjour, euh, on a eu,
ramassé), lit les nombres en chiffres et en lettres (« deux cent
quarante », « quatre-vingt-dix-neuf », « soixante et onze », « mille deux
cents », « une douzaine »).

Un nombre se rattache au mot-clé qui le suit (« 240 œufs ») ou qui le
précède (« cassés : 5 »), dans la même proposition. Un nombre qui ne touche
aucun mot-clé est ignoré : l’analyseur ne devine pas. Une valeur dite deux
fois garde la dernière, comme une correction à voix haute.

**Le texte libre passe par le même analyseur.** Un membre qui écrit
« 240 œufs 5 cassés », hors d’une conversation guidée, reçoit la même
confirmation qu’après un vocal. Si l’analyseur ne reconnaît aucune
quantité, le menu guidé actuel reprend, inchangé. Pendant une conversation
guidée, la réponse attendue (« 28 ») reste à la conversation : l’analyseur
n’intervient pas.

### Ce qui se saisit

* **La collecte**, comme dans l’application : alvéoles, œufs à l’unité,
  cassés. Les cassés sont comptés dans les œufs ramassés (ADR-053).
  « 240 œufs » seul donne 8 alvéoles et 0 à l’unité (une alvéole vaut 30
  œufs). Alvéoles et œufs cités ensemble : les deux sont gardés, les œufs à
  l’unité en plus ; s’ils sont 30 ou plus, la confirmation signale le total
  obtenu, au cas où le nombre d’œufs était déjà le total.
* **La mortalité** (« 2 morts ») : pondeuses par défaut, poussins s’ils sont
  cités, sans cause. Elle s’enregistre avec la collecte, après le même OUI.
* **L’aliment n’est pas saisi par la voix** dans cette version. S’il est
  cité, la confirmation renvoie vers le menu (« écrivez bonjour »).

### La date et la ferme

* **Aujourd’hui** par défaut, dans le fuseau de l’organisation. « Hier »,
  « avant-hier », « le 12 » (ce mois-ci, ou le mois précédent si le 12 n’est
  pas encore arrivé), « le 3 décembre ». **Jamais une date future**
  (ADR-015) : « demain » est refusé, et le message le dit.
* **La ferme citée** (« ferme Kindia », « bâtiment B ») par son nom, sans
  accent ni majuscule ; un nom court ou un numéro ne compte qu’après
  « ferme » ou « bâtiment ». Sinon la seule ferme du membre. Plusieurs fermes
  et aucune citée, ou une ferme inconnue : Wousson demande laquelle, avec la
  liste. Une ferme inconnue alors que le membre n’en a qu’une : sa ferme est
  prise, et la confirmation dit que le nom cité n’a pas été trouvé.

### Rien ne s’écrit sans OUI

La saisie comprise attend dans `whatsapp_pending_entries`, une par numéro,
30 minutes au plus. La confirmation cite ce qui a été entendu (120
caractères au plus), la ferme, la date et chaque champ :

```
J’ai entendu : « Bonjour aujourd’hui on a eu 240 œufs, 5 cassés, 30 alvéoles »

Je vais enregistrer pour Ferme Kindia, le 10/12/2026 (aujourd’hui) :
• Œufs : 240
• Cassés : 5
• Alvéoles : 30 (= 900 œufs)
• Total : 1 140 œufs

Répondez OUI pour enregistrer, NON pour annuler, ou renvoyez un vocal corrigé.
```

* **OUI** : oui, ok, d’accord, valider, yes. **NON** : non, annuler, no.
  Après l’écriture : « Saisie enregistrée ✅ » et le récapitulatif.
* **Un nouveau vocal ou un nouveau texte de saisie remplace l’attente.**
* **Un vocal pendant une conversation guidée** (ADR-052) la remplace si la
  saisie comprise passe en attente. Sinon, la conversation guidée reste.
* **Une attente expirée** : « Cette saisie a expiré, renvoyez-la. »
* **Une collecte par ferme et par jour**, comme aujourd’hui. Si elle existe,
  la confirmation le dit (« une collecte existe déjà : 230 œufs ; elle ne
  sera pas remplacée, corrigez-la dans l’application ») et seule la
  mortalité éventuelle reste à confirmer. Une correction ne passe jamais par
  WhatsApp.
* **Ce que PostgreSQL refuserait n’est pas proposé** : plus de cassés que
  d’œufs, plus de mortes que l’effectif. La confirmation explique, et ne
  demande pas OUI pour une saisie vide.
* **Avertissement seul** : une collecte de plus du double de la moyenne des
  7 derniers jours. L’éleveur peut confirmer.

L’écriture reste celle de l’ADR-052 : au nom du membre, sous RLS, avec un
`operation_id` tiré à la mise en attente. Un OUI rejoué n’écrit qu’une fois.
La ration du jour suit la collecte comme depuis l’application (ADR-047).

### Ce qui vit en base

* `whatsapp_pending_entries` : empreinte SHA-256 du numéro, membre,
  organisation, ferme (vide tant qu’elle n’est pas choisie), saisie
  comprise, transcription, source (`voice` ou `text`), expiration.
* `whatsapp_voice_usage` : empreinte et heure, rien d’autre.

L’empreinte SHA-256 du numéro sert de clé, ce n’est pas une anonymisation :
un numéro connu se retrouve en recalculant son empreinte. Les deux tables
sont réservées au service et vidées sous 24 heures.

Aucun droit pour `anon` ni `authenticated`, RLS activée et forcée.
`whatsapp_purge_pending()` efface les attentes expirées et les comptages de
plus de 24 heures ; la fonction Edge l’appelle à chaque réception, sans
`pg_cron`.

## Conséquences

* WhatsApp lit désormais la voix. L’ADR-012 reste vraie : rien ne part par
  WhatsApp sans message de l’utilisateur.
* **Coût** : une transcription par vocal (moins d’une minute), chez le
  fournisseur choisi, plafonnée à 20 par numéro et par jour. Une saisie
  vocale coûte deux réponses WhatsApp au lieu de cinq ou six.
* **Un sous-traitant de plus** reçoit des données personnelles (la voix).
  La politique de confidentialité doit le nommer avant que
  `VOICE_INPUT_ENABLED` passe à `true` en production.
* **Le français seulement** dans cette version : les mots-clés et les nombres
  en lettres sont français, et la transcription est demandée en `fr`. Un
  compte en anglais garde la conversation guidée ; l’analyseur anglais
  demandera son propre travail.
* Les erreurs de transcription sur les nombres (« cent » entendu « sans »)
  ne sont pas rattrapées : c’est le rôle de la confirmation.

## Vérifications

Fonctions pures (`deno test`) :

* Au moins vingt-cinq phrases réalistes, en chiffres et en lettres, avec et
  sans ponctuation ; les phrases sans chiffre ne produisent aucune saisie.
* Les dates : hier, avant-hier, « le 12 », une date future refusée.
* Les fermes : citée, inconnue, plusieurs sans citation.
* Les contrôles : collecte existante, cassés supérieurs aux œufs, double de
  la moyenne, mortes au-delà de l’effectif.
* La transcription avec un fournisseur simulé : succès, statut 500, délai
  dépassé, choix de groq, sans clé.

Tests base :

* `whatsapp_pending_entries` et `whatsapp_voice_usage` sont fermées à `anon`
  et `authenticated`.
* Le vingt-et-unième vocal en 24 heures est refusé ; la purge n’efface que
  ce qui a expiré.

Fonction Edge :

* Un vocal d’un numéro inconnu n’est pas téléchargé.
* Rien ne s’écrit sans OUI ; une attente expirée n’écrit rien.
