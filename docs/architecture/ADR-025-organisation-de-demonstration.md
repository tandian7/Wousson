# ADR-025 : Une organisation de démonstration, en lecture seule

**Statut** : remplacée par [ADR-031](ADR-031-pas-de-demonstration.md), le jour de son déploiement
**Date** : 2026-09-23
**Remplace** : rien
**Liée à** : [ADR-002](ADR-002-multi-tenancy-rls.md), [ADR-003](ADR-003-evenements-source-de-verite.md), [ADR-010](ADR-010-suivi-par-periode.md), [ADR-012](ADR-012-alertes-calculees-a-la-demande.md), [ADR-023](ADR-023-inscription-en-libre-service.md)

## Contexte

Wousson se vend sur ce qu'il calcule : taux de ponte, coût par alvéole,
marge du mois. Rien de cela n'apparaît avant deux semaines de saisie.
Un inscrit en libre-service (ADR-023) ouvre une application vide et doit
croire sur parole ce qu'elle montrera plus tard.

Trois façons de lui montrer des chiffres ont été écartées :

* **Remplir sa propre organisation.** Les événements sont immuables et
  se corrigent par contre-passation (ADR-003), la clôture fige les mois
  (ADR-016), et tôt ou tard un client saisit sa vraie collecte dans la
  ferme d'exemple. Ses totaux mêleraient alors le faux et le vrai.
* **Une démo sans compte.** Elle ouvrirait la lecture à `anon`, qui n'a
  aujourd'hui accès à aucune table d'exploitation.
* **Un compte de démonstration partagé.** Un mot de passe public est un
  accès anonyme déguisé, et son titulaire, responsable de l'organisation,
  pourrait changer ce mot de passe, inviter, clôturer.

## Décision

**Une seule organisation de démonstration, lisible par tout compte
authentifié, modifiable par aucun.**

### La marque

`organizations.is_demo boolean not null default false`, avec un index
unique partiel qui en admet **une au plus**. Aucune policy ne permet de
poser la marque : elle ne s'écrit que par migration.
`app.is_demo_org(organization_id)` la lit.

### La lecture

Chaque table d'exploitation gagne **une policy supplémentaire, en lecture
seule** :

```sql
create policy <table>_demo_select on public.<table>
  for select to authenticated
  using (app.is_demo_org(organization_id));
```

Les policies existantes ne sont pas touchées. PostgreSQL combine les
policies permissives par `or` : un membre lit toujours sa propre
organisation par les siennes, et tout compte lit la démo par celle-ci.
**Aucune policy d'écriture n'est ajoutée.** Personne n'est membre de la
démo, donc aucune policy existante ne s'y ouvre en écriture.

Les cinq vues et les fonctions d'agrégat sont en `security_invoker` :
elles suivent les policies, et la démo passe par elles sans une ligne de
plus. **Ce que montre la démo est ce que calcule le produit.**

Hors de la démo, par construction :

* les tables d'administration : `organization_members`, `invitations`,
  `audit_log`, abonnements, règlements ;
* les justificatifs (`attachments` et Storage) : la démo n'en a pas ;
* les profils, sauf ceux des membres fictifs de la démo, pour que
  « saisi par » affiche un nom.

### Les membres fictifs

La démo est tenue par des personnages : un responsable, un gestionnaire.
Ce sont des comptes Auth **sans mot de passe utilisable**, en adresse
`.invalid` : ils signent les saisies (`created_by`) et ne peuvent pas se
connecter.

### Les données

**Une tâche `pg_cron` ajoute chaque nuit la journée de la veille** :
collecte, sorties d'aliment, parfois une mortalité, une vente, une
dépense ; la clôture du mois précédent au début de chaque mois. Elle
comble **tous** les jours manquants jusqu'à la veille, si bien qu'une nuit
manquée se rattrape d'elle-même.

* Elle s'exécute en `postgres`, qui contourne RLS, et n'écrit que dans
  l'organisation marquée `is_demo`. Elle le vérifie avant toute écriture.
* Chaque ligne porte un `operation_id` dérivé de sa date et de son type
  (UUID v5). Deux exécutions simultanées, ou une relance, ne créent aucun
  doublon : c'est la contrainte `unique (organization_id, operation_id)`
  qui refuse, comme pour une saisie réelle.
* Les valeurs suivent une ferme plausible : autour de 1 200 pondeuses et
  d'un lot de poussins, un taux de ponte qui varie, un prix de l'aliment
  qui bouge. Elles sont tirées d'une graine dérivée de la date : la même
  journée donne toujours les mêmes chiffres.

`pg_cron` est une extension de PostgreSQL, fournie par Supabase. Ce n'est
ni une dépendance du client, ni un service de plus, ni un secret.

### Dans l'application

« Voir la démonstration » ouvre une portée à part : l'organisation de
démo, avec **les seules permissions de lecture du responsable**.
Indicateurs, marges, coût par alvéole et cheptel sont visibles ; aucun
bouton de saisie n'apparaît, parce que `access.can` ne les accorde pas.
Un bandeau permanent dit que ce ne sont pas ses données, et le retour à
sa propre organisation est à un geste.

Le serveur refuserait de toute façon : le client n'est pas la couche de
sécurité.

## Conséquences

**Un inscrit voit des marges dès la première minute**, calculées par le
même code que les siennes.

**La démo coûte une ligne par table et par jour.** Une journée produit
une dizaine de lignes au plus : quelques milliers par an.

**C'est une exception à l'isolation de l'ADR-002, et elle est bornée par
construction.** Une seule organisation peut porter la marque, et seule
une migration peut la poser. Si une migration marquait par erreur une
organisation réelle, ses données seraient lues par tous : c'est le risque
que cette décision accepte, et c'est pourquoi une vérification l'arrête.

**Le pilotage (ADR-026) et la facturation l'ignorent.** Elle n'a pas
d'abonnement, donc jamais d'échéance, et ne compte ni comme inscription
ni comme client actif.

**Le contrat de parité doit l'ignorer.** `permission-parity.mjs` compare
les policies rôle par rôle ; une policy `*_demo_select` ne nomme aucun
rôle, et elle ne doit pas apparaître comme un droit du gestionnaire.

## Vérifications

* Un compte sans appartenance lit la démo, et aucune autre organisation.
* Aucun compte ne peut insérer, modifier ou supprimer une ligne de la
  démo, sur aucune table, même responsable d'une autre organisation.
* `anon` ne lit rien de la démo.
* Une seconde organisation `is_demo` est refusée par l'index ; la marque
  ne peut pas être posée par une requête authentifiée.
* Les tables d'administration de la démo restent illisibles.
* Deux exécutions de la tâche sur la même journée ne créent aucun
  doublon ; une semaine manquée est comblée en une exécution.
* `npm run test:mutations` gagne une faille : une policy de démo qui
  oublierait `is_demo` et ouvrirait toutes les organisations.
