# ADR-012 — Les alertes se calculent à la demande, pour une seule personne

**Statut** : acceptée
**Date** : 2026-08-31
**Remplace** : rien
**Liée à** : [ADR-002](ADR-002-multi-tenancy-rls.md), [ADR-003](ADR-003-evenements-source-de-verite.md), [ADR-004](ADR-004-acces-support-plateforme.md), [ADR-008](ADR-008-supabase-source-unique.md)

## Contexte

Trois conditions appellent une réaction et n'ont personne pour la signaler :
un article passé sous son seuil, une vente impayée au-delà du délai, une
journée sans collecte. Elles se lisent déjà dans les données — `inventory_levels`,
`sale_balances`, `egg_collections` — mais rien ne va les chercher.

L'écran « Activité » du gestionnaire les affichait. Il ne prévenait personne :
il fallait l'ouvrir pour savoir qu'il y avait quelque chose à y voir, et
seul le gestionnaire l'avait. L'agent qui oublie une collecte et le
responsable qui attend un règlement n'apprenaient rien.

Deux contraintes encadrent la solution :

1. **La pile n'a pas d'ordonnanceur.** Ni `pg_cron`, ni tâche planifiée, ni
   worker. En ajouter un est une décision d'exploitation à part entière —
   une tâche qui tourne toutes les heures sur toutes les organisations est
   un coût permanent, et une panne silencieuse quand elle s'arrête.
2. **Aucun canal d'envoi n'existe.** L'e-mail transactionnel et le SMS
   engagent un fournisseur, un coût par message et une adresse d'expédition
   vérifiée. Brevo ne sert aujourd'hui qu'aux courriels d'authentification,
   par le relais SMTP de GoTrue.

## Décision

**Les alertes sont produites par le client, à l'ouverture, et seulement
pour l'appelant.**

`public.refresh_notifications()` — `security definer` — lit `auth.uid()` en
premier et ne s'en écarte jamais : aucun paramètre ne désigne un
destinataire. Elle balaie les trois conditions dans le périmètre de fermes
de l'appelant, et insère ce qui manque.

**Une alerte est adressée à une personne.** `user_id = auth.uid()` est la
seule règle de lecture : ni le responsable ni personne ne lit la boîte d'un
autre. Il n'y a pas de lecture par organisation.

**Le client n'écrit rien.** `authenticated` ne reçoit que `select` sur
`notifications` et `notification_preferences` ; le marquage « lu » et les
réglages passent par des fonctions qui ne touchent que ce qu'elles doivent.
Sans cela, un membre pourrait réécrire le texte de son alerte — pire que
d'en fabriquer une fausse, puisque rien ne le montrerait.

**L'idempotence tient par deux règles, pas une** (question 2 des neuf) :

- la contrainte `unique (user_id, kind, subject_id, occurred_on)` interdit
  deux lignes pour le même sujet le même jour — rejouer ne crée rien ;
- tant qu'une alerte n'est pas lue, la même condition n'en produit pas
  d'autre. Sans cette seconde règle, un stock bas pendant trois semaines
  aurait produit vingt-et-une lignes identiques, et la liste serait devenue
  illisible.

**Un rôle ne s'abonne pas à ce qui ne le regarde pas.**
`app.notification_audience` fixe qui est concerné : l'agent ne reçoit pas
les créances — le titre d'une alerte de créance porte le nom d'un client et
un montant — et le gestionnaire ne reçoit pas les collectes manquantes, qu'il
ne ramasse pas. `set_notification_preference` refuse une alerte étrangère au
rôle, et l'écran ne la propose pas.

**Un seul canal est en service : l'application.** Le type
`notification_channel` accepte déjà `email` et `sms`, et les préférences
correspondantes s'enregistrent. Le jour où un canal existe, les choix
s'appliquent sans migration ni ressaisie.

## Conséquences

**Ce qu'on gagne.** Aucune infrastructure nouvelle, aucun coût par message,
aucune tâche à surveiller. La production d'alertes se teste comme le reste,
en transaction annulée. Et une notification que personne n'ouvre
l'application pour lire n'a de toute façon pas de lecteur : la produire
d'avance n'aurait servi à rien tant que l'application est le seul canal.

**Ce qu'on perd, et c'est réel.** Un utilisateur qui n'ouvre pas
l'application n'est prévenu de rien. Une créance échue le lundi n'existe
qu'au prochain lancement. C'est acceptable **parce que** le canal est
interne ; ce ne le serait plus le jour où l'e-mail arrive, et ce jour-là il
faudra un ordonnanceur — c'est la condition du retour, pas un détail
d'implémentation.

**L'écran « Activité » a été supprimé** avec cette décision. Il montrait les
mêmes trois choses, depuis les mêmes données, pour un seul rôle. Le
gestionnaire arrive désormais sur Stocks.

**`organizations.receivable_due_days`** décide à partir de quand un impayé
est en retard — 30 jours par défaut, borné entre 1 et 365. Il n'a aucun
écran : il se change en SQL, comme `collection_backfill_days`, pour la même
raison (le responsable n'a jamais `organizations.manage`).

## Ce qui ferait revenir sur cette décision

Un canal d'envoi hors application. Il rendrait la production paresseuse
absurde — on n'envoie pas un SMS parce que le destinataire a ouvert
l'application — et imposerait :

- un ordonnanceur, et la surveillance qui va avec ;
- une production par organisation et non par appelant, donc une fonction
  qui écrit pour autrui, donc un garde-fou différent de `auth.uid()` ;
- une trace des envois, pour ne pas envoyer deux fois ce qui a déjà été
  envoyé une fois.

Aucun de ces trois points n'est difficile. Ils ne se décident simplement
pas en passant.
