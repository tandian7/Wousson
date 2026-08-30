# ADR-003 : Les evenements sont la source de verite

* Statut : accepte
* Date : 2026-08-26
* Portee : cheptel, production, stocks, finances

> **Le principe tient ; son porteur a change.** L'[ADR-009](ADR-009-la-ferme-porte-le-cheptel.md)
> a retire les lots et les batiments : c'est desormais la FERME qui porte
> l'effectif. Partout ou ce texte dit « lot », lire « ferme ».
>
> Concretement : `flock_events` est devenue `livestock_events`,
> `flock_populations` est devenue `farm_populations`, et le regroupement se
> fait par `farm_id`. La regle -- aucun agregat stocke, tout se reconstruit
> depuis les evenements -- est inchangee, et c'est elle qui a rendu ce
> changement de porteur possible sans perdre une seule donnee : il a suffi
> de resommer.
>
> L'exemple du transfert entre lots decrit plus bas vaut desormais pour un
> transfert entre FERMES d'une meme organisation.

## Contexte

`CLAUDE.md` fixe la regle : « Effectif actuel = effectif initial + arrivages
- mortalites - reformes. Calcule depuis les evenements, jamais stocke comme
source de verite. »

Un compteur stocke se desynchronise toujours. Il suffit d'un rejeu de
synchronisation, d'une suppression, d'une correction retroactive ou d'un
crash entre deux ecritures. Et une fois desynchronise, plus rien ne permet
de savoir quelle valeur etait la bonne.

Le produit doit en outre repondre a « quel etait l'effectif de ce lot le 14
mars ? », question a laquelle un compteur courant ne repond pas.

## Decision

### 1. Aucun agregat n'est stocke comme verite

Ni effectif de lot, ni niveau de stock, ni total de creance. Ces valeurs
sont **calculees** a partir des lignes d'evenements.

Si une lecture devient couteuse, la reponse est une vue materialisee
rafraichie depuis les evenements, jamais une colonne mise a jour a la main.
Une vue materialisee peut etre reconstruite ; une colonne derivee, non.

### 2. L'effectif initial est un evenement d'arrivage

`flocks` ne porte pas de colonne `initial_count`. La population de depart
est enregistree comme une ligne de `flock_events` de type `arrival`, marquee
`is_initial`.

La formule de `CLAUDE.md` devient :

```
effectif = somme(arrival) + somme(transfer_in)
         - somme(mortality) - somme(culling) - somme(transfer_out)
```

Une seule regle de calcul au lieu de deux termes de natures differentes. Un
correctif sur la population de depart devient un evenement corrigeable et
date, au lieu d'une colonne ecrasee sans trace.

### 3. Un transfert s'ecrit en deux lignes

Un transfert entre lots produit un `transfer_out` sur le lot source et un
`transfer_in` sur le lot destination, relies par un `transfer_group_id`
commun.

Chaque ligne appartient ainsi a exactement un lot, et l'effectif de
n'importe quel lot reste une simple somme sur ses propres lignes. Une ligne
unique portant deux lots obligerait chaque calcul a traiter un cas
particulier, et donc a l'oublier un jour.

L'ecriture des deux lignes est atomique : meme transaction, et une
contrainte differee verifie que les quantites s'equilibrent.

### 4. Un evenement ne se modifie pas, il se contre-passe

Un evenement errone n'est ni modifie ni supprime. Il est annule par un
evenement inverse portant `reverses_event_id`.

C'est la meme regle que celle imposee aux ecritures financieres par
`docs/finance-billing.md`, appliquee au cheptel. Elle preserve l'historique
et rend toute correction visible et attribuable.

### 5. Le stock suit la meme logique

`inventory_items` decrit un article. Il ne porte aucune quantite. Le niveau
courant est la somme de `inventory_movements`, entrees positives et sorties
negatives.

La consommation automatique d'aliment deduite d'un ratio produit un
mouvement normal, de type `consumption`, avec la mention de son origine
calculee. Elle est donc visible, tracable et annulable comme les autres.

## Consequences

Positif :

* L'etat a n'importe quelle date passee est reconstructible, sans
  instrumentation supplementaire.
* Un rejeu de synchronisation ne peut pas corrompre un compteur, puisqu'il
  n'y a pas de compteur.
* Deux appareils qui saisissent chacun une mortalite produisent deux
  evenements distincts, tous deux justes. C'est le comportement voulu pour
  une donnee additive.
* Toute correction laisse une trace, ce qui sert directement l'audit exige
  par `docs/database.md`.

Negatif, et ce qu'on en fait :

* Lire un effectif coute une agregation. Un index sur
  `(organization_id, flock_id, occurred_at)` la rend efficace ; une vue
  materialisee prendra le relais si la mesure le justifie, pas avant.
* L'interface doit presenter des contre-passations sans derouter
  l'utilisateur. C'est un travail d'UX, traite au moment de la feature.
* Le volume de lignes croit avec l'activite. C'est le prix de
  l'auditabilite, et il est faible pour ce domaine.

## Alternatives ecartees

**Un compteur mis a jour par trigger.** Rapide a lire, mais la valeur
devient irrecuperable des qu'un trigger est desactive, qu'une migration
touche la table ou qu'une correction retroactive intervient. Et
l'historique reste inaccessible.

**Un compteur denormalise avec recalcul periodique.** Introduit une fenetre
pendant laquelle la valeur affichee est fausse sans que personne ne le
sache. Inacceptable pour une donnee sur laquelle l'exploitant prend des
decisions.

**Un event store generique.** Sur-ingenierie pour ce domaine. Des tables
d'evenements typees restent lisibles en SQL, indexables et comprehensibles
par un humain qui ouvre la base.
