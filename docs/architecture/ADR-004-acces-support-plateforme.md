# ADR-004 : L'acces support de la plateforme ne passe pas par RLS

* Statut : accepte
* Date : 2026-08-26
* Portee : securite, roles, audit

## Contexte

`docs/roles-access.md` decrit `platform_admin` comme un utilisateur interne
qui « consulte ce qui est necessaire au support » et precise :

> `support` signifie intervention dans le cadre des fonctions
> d'administration et de support prevues, jamais un acces illimite non
> audite.

La formulation la plus simple consisterait a ajouter
`or app.is_platform_admin()` a chaque politique de lecture. Un membre de
l'equipe Wousson lirait alors n'importe quelle ligne de n'importe quel
client, depuis n'importe quel client SQL, sans qu'aucune trace ne subsiste.

C'est exactement l'acces illimite non audite que le document interdit.

## Decision

`platform_admin` obtient des politiques RLS sur les tables
**d'administration** uniquement :

```
organizations          lecture, modification
organization_members   lecture, modification
farms                  lecture
farm_members           lecture, modification
invitations            lecture, modification
plans                  lecture
subscriptions          lecture
subscription_events    lecture
audit_log              lecture
```

Il n'obtient **aucune** politique sur les donnees metier : `houses`,
`flocks`, `flock_events`, `egg_collections`, `inventory_items`,
`inventory_movements`, `expenses`, `sales`, `payments`, `attachments`,
`sync_operations`.

Un `platform_admin` qui interroge `egg_collections` recoit zero ligne.

L'acces support aux donnees metier, lorsqu'il deviendra necessaire, passera
par une Edge Function dediee qui, dans une seule et meme transaction :

1. verifie que l'appelant figure dans `app.platform_admins` ;
2. exige un motif et une reference de ticket ;
3. ecrit une ligne dans `audit_log` avec `is_platform_actor = true` ;
4. retourne les donnees demandees, limitees a la portee du ticket.

L'index partiel `audit_log_platform_actor_idx` existe deja pour rendre ces
interventions isolables instantanement.

Cette fonction n'est pas ecrite tant qu'aucun besoin de support reel ne
s'est manifeste. La decision structurante est de ne pas ouvrir la porte
d'ici la.

## Consequences

Positif :

* Aucun acces silencieux aux donnees d'un client n'est possible, pas meme
  par un membre de l'equipe.
* Le jour ou l'acces support sera ouvert, il le sera par un chemin unique,
  trace par construction, et non par une clause disseminee dans trente
  politiques.
* La reponse a « qui a consulte les donnees de ce client » est une requete
  sur un index existant, pas une enquete.
* Un compte `platform_admin` compromis ne donne pas acces aux donnees
  metier de tous les clients.

Negatif, et ce qu'on en fait :

* Le support ne peut pas, aujourd'hui, reproduire ce que voit un client.
  C'est assume : tant que le produit n'a pas de clients en production, le
  besoin est theorique. Il sera couvert par l'Edge Function decrite plus
  haut, pas par un elargissement des politiques.
* Une intervention urgente passe par la cle `service_role`, cote serveur
  et hors RLS. Cet usage doit rester exceptionnel et journalise.

## Alternative ecartee

**Ajouter `or app.is_platform_admin()` partout.** Simple a ecrire, mais
elle transforme une regle de gouvernance en clause technique repetee
trente fois. Il suffirait d'une politique ecrite trop largement pour que
l'exception devienne la regle, et rien dans le systeme ne signalerait la
derive.

## Note connexe sur `force row level security`

L'ADR-002 presente `force row level security` comme soumettant le
proprietaire de la table aux politiques. C'est exact, mais incomplet : un
role portant l'attribut `BYPASSRLS` contourne RLS quoi qu'il arrive.

Sur ce projet, `postgres` et `service_role` portent tous deux `BYPASSRLS`.
`force` protege donc contre un usage direct du role proprietaire sans cet
attribut, pas contre `service_role`. C'est precisement pourquoi la cle
`service_role` ne quitte jamais le serveur.
