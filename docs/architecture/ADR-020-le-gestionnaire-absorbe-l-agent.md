# ADR-020 — Le gestionnaire absorbe l'agent terrain

**Statut** : acceptée
**Date** : 2026-09-07
**Liée à** : [ADR-005](ADR-005-navigation-par-role.md), [ADR-009](ADR-009-la-ferme-porte-le-cheptel.md), ~~[ADR-011](ADR-011-le-responsable-saisit-la-collecte.md)~~, [ADR-016](ADR-016-cloture-mensuelle.md)

## Contexte

Le produit distinguait trois rôles clients. Trois droits n'appartenaient
qu'au dernier, l'agent terrain, et cette exclusivité était revendiquée :

> Trois droits sont **exclusifs à l'agent terrain** : enregistrer une
> collecte, déclarer une mortalité, sortir de l'aliment. C'est ce qui rend
> l'origine d'une saisie certaine.

Cette exclusivité avait un prix, écrit noir sur blanc dans
`docs/roles-access.md` :

> Conséquence assumée : si l'agent est absent, personne ne peut enregistrer
> la collecte du jour.

L'[ADR-011](ADR-011-le-responsable-saisit-la-collecte.md) avait tenté de le
faire baisser en ouvrant la collecte au responsable. Elle a été abandonnée :
partager un geste entre deux rôles rend indiscernable qui a réellement
compté, et le remède était pire que le mal.

**Ce qui a changé n'est pas l'arbitrage : c'est le terrain.** Le rôle
n'existe pas dans les fermes visées. Une exploitation de pondeuses en Guinée
n'emploie pas quelqu'un dont le métier serait de saisir. Celui qui ramasse
les œufs le soir est le même que celui qui note l'achat d'aliment le matin,
et c'est le gestionnaire de la ferme. Un rôle de plus ne décrivait pas une
personne de plus : il obligeait à créer deux comptes pour un seul métier,
puis à choisir lequel ouvrir selon l'heure de la journée.

Le coût s'est donc payé sans jamais rien acheter : quand la ferme n'avait pas
d'agent, la collecte du jour n'était enregistrable par personne.

## Décision

**Le rôle `field_agent` disparaît. Le gestionnaire de ferme reprend ses
trois gestes.**

Il reste deux rôles clients : le responsable, qui décide et lit les
résultats, et le gestionnaire, qui fait tourner la ferme et enregistre tout
ce qui s'y passe.

| Permission | Avant | Après |
| --- | --- | --- |
| `production.create` | agent terrain | **gestionnaire** |
| `production.update` | agent terrain | **gestionnaire** |
| `livestock.mortality.create` | agent terrain | **gestionnaire** |
| `inventory.consume` | agent terrain | **gestionnaire** |

Le responsable ne gagne rien. Il ne saisit ni collecte, ni mortalité, ni
mouvement : c'est le geste de son équipe, et le lui donner recréerait
exactement la confusion que l'ADR-011 avait refusée.

### La règle « un geste appartient à un seul rôle » tient toujours

Elle n'est pas levée : elle s'applique à une équipe qui a un membre de moins.
Chacun des quatre droits transférés reste détenu par **un seul rôle**, et
l'ensemble reste non emboîté — le responsable n'a pas « tout ce qu'a le
gestionnaire, plus le reste ».

### Ce que cette décision coûte

**L'origine d'une saisie ne se déduit plus du rôle.** Auparavant, une
mortalité ne pouvait venir que d'un agent ; le rôle suffisait à savoir qui
avait compté. Désormais, plusieurs gestionnaires d'une même ferme peuvent
tous enregistrer la collecte.

La traçabilité descend donc du rôle vers **la personne**, qui est le seul
niveau où elle était exacte de toute façon. `inventory_movements.created_by`
est posé par PostgreSQL depuis le jeton vérifié et refuse toute autre valeur
([migration du 2 septembre](../../supabase/migrations/20260902141458_la_signature_du_mouvement_ne_se_delegue_pas.sql)) ;
`egg_collections` et `livestock_events` portent la même colonne. Savoir *qui*
a compté reste possible, et reste vrai. Ce qu'on perd est la possibilité de
le déduire sans regarder.

### Le type PostgreSQL garde la valeur

`public.org_role` conserve `'field_agent'`, pour deux raisons :

1. **`audit_log.actor_role` en contient déjà.** Le journal enregistre ce qui
   était vrai au moment de l'écriture. Effacer la valeur réécrirait le passé,
   ce qu'un journal ne fait pas.
2. PostgreSQL ne sait pas retirer une valeur d'un type énuméré. Y parvenir
   supposerait de recréer le type, donc de démonter et remonter toutes les
   policies et toutes les fonctions qui le nomment — un risque réel pour un
   gain purement cosmétique.

La valeur survit dans le type, et **nulle part ailleurs** : un garde-fou
refuse toute nouvelle attribution, sur l'appartenance comme sur l'invitation,
quel que soit le chemin d'écriture, fonctions `security definer` comprises.
Le côté Dart, lui, ne la connaît plus : `OrgRole.tryParse('field_agent')`
rend `null`, ce qui vaut aucun droit — jamais un repli permissif.

### Les comptes existants deviennent gestionnaires

Chaque membre et chaque invitation en attente portant `field_agent` passe à
`farm_operator` dans la migration. Personne ne perd l'accès, personne n'a à
être réinvité, et l'historique des saisies reste attribué à son auteur.

Le trigger d'audit fait le reste sans qu'on le lui demande : un changement de
rôle sur `organization_members` s'écrit `permission_change` dans `audit_log`.
La bascule est donc lisible ligne par ligne, sans acteur et avec
`is_platform_actor` à faux — la signature d'une migration, pas d'un acte
administratif.

### Navigation

Le gestionnaire ouvre désormais sur **Collecte**. C'est le geste de sa
journée qui a une heure : les œufs se ramassent quand ils se ramassent, et
manquer le soir est définitif, alors qu'un achat d'aliment se note le
lendemain sans que rien ne soit perdu.

| | 1 | 2 | 3 | 4 | 5 |
| --- | --- | --- | --- | --- | --- |
| Avant | Stocks | Ventes | Dépenses | Compte | |
| Après | **Collecte** | Stocks | Ventes | Dépenses | Compte |

Aliment, Historique et Mortalités descendent dans « Autres fonctionnalités »,
où le filtrage par permission les fait apparaître seul : aucune de ces
entrées n'est nommée par rôle, elles suivent la matrice.

C'est un aveu à porter : **déclarer une mortalité redevient un geste
quotidien hors de la barre**, exactement le défaut que `docs/roles-access.md`
signalait déjà chez l'agent. La barre est pleine à cinq, et cette ADR ne
règle pas ce point. Sa fusion dans l'écran Collecte reste la piste — un seul
écran de fin de journée : combien d'œufs, combien de mortes.

## Conséquences

**La collecte du jour n'est plus jamais orpheline.** Une ferme a toujours au
moins un gestionnaire ; le cas « personne ne peut enregistrer aujourd'hui »
disparaît sans qu'aucun geste ait été partagé entre deux rôles.

**Le gestionnaire porte beaucoup.** De la collecte du soir aux ventes du
mois, c'est le prix de la fidélité au terrain : une seule personne fait
réellement tout cela.

**Une invitation demande toujours une ferme.** `needsFarm` ne change pas de
réponse : le gestionnaire travaille *dans* une ferme, comme l'agent avant
lui. Seul le responsable reste au niveau de l'organisation.

**Les alertes suivent.** `app.notification_audience` cesse de nommer l'agent :
la collecte manquante s'adresse désormais au responsable et au gestionnaire.

**Un ancien build comprend le rôle autrement.** Le rôle est lu sur le
serveur à chaque résolution du contexte, et l'application ne l'interprète
qu'avec la matrice qu'elle embarque :

* **Ancien build, base migrée.** Un ancien agent est désormais
  `farm_operator`, mais l'ancien build lui applique l'ancienne matrice du
  gestionnaire : ni Collecte, ni Mortalités, ni Aliment. PostgreSQL
  l'autoriserait, l'interface ne le propose pas. La collecte du jour devient
  impossible à saisir pour lui jusqu'à la mise à jour.
* **Nouveau build, base non migrée.** `field_agent` n'est plus reconnu :
  l'agent n'obtient aucun droit et ouvre un produit vide.

Aucune donnée n'est perdue dans l'un ou l'autre cas, mais la saisie est
bloquée. D'où un ordre imposé : **`supabase db push` d'abord, puis le
déploiement du nouveau build Flutter immédiatement après**, sans attendre
et hors de l'heure de la collecte du soir. Le Web se met à jour au
chargement suivant ; Android et iOS dépendent de la publication en store,
et l'intervalle y dure jusqu'à la mise à jour de l'appareil.

## Ce qui ferait revenir sur cette décision

Une exploitation assez grande pour que la saisie terrain et la tenue des
comptes soient deux emplois distincts, tenus par deux personnes qui ne se
remplacent pas. Ce jour-là, le besoin ne sera pas « remettre `field_agent` » :
ce sera un rôle **restreint**, sans finances ni stocks, défini par ce que son
titulaire ne doit pas voir. Cela s'écrira dans une ADR à son tour, et la
valeur d'énumération sera toujours là pour l'accueillir.
