# ADR-024 : Le responsable peut aussi saisir

**Statut** : remplacée par [ADR-027](ADR-027-le-responsable-distribue-les-gestes.md), avant tout déploiement
**Date** : 2026-09-22
**Remplace** : rien
**Liée à** : [ADR-005](ADR-005-navigation-par-role.md), ~~[ADR-011](ADR-011-le-responsable-saisit-la-collecte.md)~~, [ADR-016](ADR-016-cloture-mensuelle.md), [ADR-020](ADR-020-le-gestionnaire-absorbe-l-agent.md), [ADR-023](ADR-023-inscription-en-libre-service.md)

## Contexte

Celui qui s'inscrit seul (ADR-023) devient responsable de son
organisation. Or la collecte, la mortalité et la sortie d'aliment
appartiennent au seul gestionnaire (ADR-020), et les rôles ne s'emboîtent
pas. **Un éleveur qui travaille seul ne peut donc pas enregistrer un œuf.**

Le seul contournement aujourd'hui : s'inviter soi-même comme gestionnaire
avec une seconde adresse, puis changer de compte selon le geste. C'est
exactement ce que l'ADR-020 reprochait à l'agent terrain : deux comptes
pour un seul métier.

Tant que l'équipe Wousson ouvrait chaque client, elle pouvait l'expliquer.
En libre-service, personne n'est là pour le faire.

Le schéma ne permet pas le cumul : `organization_members` porte un seul
`role`, et la contrainte `organization_members_unique_membership` interdit
une seconde appartenance.

## Décision

**Un responsable peut déclarer qu'il saisit lui-même.** Il reçoit alors,
en plus des siens, les droits du gestionnaire. Ses droits sont l'union des
deux matrices ; aucune des deux ne change.

### Un drapeau, pas une liste de rôles

`organization_members` gagne `also_operates boolean not null default false`,
qui n'a de sens que pour `farm_manager` (contrainte `check`).

On aurait pu passer `role` à un tableau de rôles. On ne le fait pas : il
n'existe que deux rôles clients, donc un seul cumul possible, et le
tableau obligerait à réécrire les 41 lectures directes de `om.role`, les
gardes d'appartenance et `audit_log.actor_role`, pour une généralité dont
personne n'a besoin. Le drapeau ne touche qu'aux fonctions qui décident :

* `app.has_org_role` : un membre qui porte le drapeau répond aussi à
  `farm_operator`. Les 116 appels et les 55 policies restent inchangés.
* **Les fonctions `security definer` qui lisent `om.role` elles-mêmes**,
  sans passer par `has_org_role`. Elles comparent une valeur unique et
  ignoreraient le drapeau. Inventaire au 2026-09-22 :
  `record_laying_start` (refuse tout ce qui n'est pas `farm_operator`),
  `refresh_notifications`, `set_notification_preference` et
  `my_notification_preferences` (filtrent par
  `notification_audience`). `record_farm_transfer` accepte déjà le
  responsable. Une fonction `app.current_member_roles(org)` rend les rôles
  effectifs, drapeau compris : **toute fonction future qui décide par rôle
  passe par elle ou par `has_org_role`**, jamais par `om.role`.

  À l'implémentation, seule `record_laying_start` a dû changer. Les trois
  fonctions de notification donnent le même résultat sans retouche, parce
  que toute alerte adressée au gestionnaire l'est aussi au responsable.
  Un test tient cet invariant : le jour où une alerte serait réservée au
  gestionnaire, il échoue et impose de les faire passer par
  `current_member_roles`.
* `app.current_user_farm_ids` : rien à changer, le responsable voit déjà
  toutes les fermes de son organisation.
* `current_user_context` renvoie le drapeau ; le client en déduit sa
  matrice.

Le cumul se fait dans ce sens seulement. Un gestionnaire ne devient pas
responsable par un drapeau : ce serait une élévation de privilège, que
les gardes d'appartenance refusent déjà.

### Qui le pose

* `create_own_organization` le pose sur demande. L'assistant d'accueil
  demande « Vous saisissez vous-même la collecte ? » ; la réponse attendue
  est oui.
* Un responsable l'active ou le retire **sur sa propre appartenance**, par
  une fonction dédiée, depuis Paramètres. Ce n'est pas une élévation : il
  pouvait déjà obtenir ces droits en invitant une seconde adresse. Le
  changement s'écrit `permission_change` dans `audit_log`, comme tout
  changement de rôle.
* Il ne le pose pas sur un autre responsable : chacun déclare pour soi ce
  qu'il fait sur le terrain.

### Application

`AccessScope` porte `alsoOperates`. `PermissionMatrix` rend
`_farmManager ∪ _farmOperator` pour ce cas, en un seul endroit : aucun
`if` de rôle n'apparaît ailleurs.

La barre du responsable compte quatre onglets ; celui qui saisit en a
cinq : **Collecte**, puis Effectif, Finances, Production, Compte. Le
geste du soir vient en premier, comme chez le gestionnaire (ADR-020).
Stocks, Ventes et Dépenses restent dans « Autres fonctionnalités », où le
filtrage par permission les fait apparaître.

## Pourquoi l'ADR-011 ne s'applique pas

L'ADR-011 ouvrait la collecte **au rôle** responsable, pour tous les
responsables. Elle a été abandonnée parce qu'un geste partagé entre deux
rôles rend indiscernable qui a réellement compté.

Ici, le geste n'est pas partagé : il reste au gestionnaire, et c'est une
**personne** qui déclare en porter les deux rôles. Depuis l'ADR-020, la
traçabilité est déjà descendue au niveau de la personne : `created_by` est
posé par PostgreSQL depuis le jeton et refuse toute autre valeur.

## Conséquences

**L'éleveur seul saisit dès la première minute**, avec un seul compte.

**La séparation des tâches disparaît chez lui.** Il saisit sa collecte et
clôture lui-même son mois (ADR-016) : personne ne relit ce qu'il a
compté. C'est la réalité d'une ferme tenue par une seule personne, pas un
défaut que le produit pourrait corriger. Le jour où il embauche un
gestionnaire, il retire le drapeau.

**`audit_log.actor_role` dit `farm_manager` pour une collecte saisie par
un responsable qui saisit.** Le journal n'invente pas de rôle : il dit
l'appartenance, et l'auteur exact reste `actor_id`.

**Le contrat de parité s'élargit.** `permission-parity.mjs` compare
aujourd'hui la matrice Dart aux policies rôle par rôle. Il gagne un
troisième profil, « responsable qui saisit », dont l'union doit coïncider
des deux côtés.

**Ordre de déploiement**, comme pour l'ADR-020 : `db push`, puis le build.
Un ancien build ignore le drapeau et n'affiche pas la collecte ; aucune
donnée n'est en jeu, et personne ne porte le drapeau avant que
l'assistant ou Paramètres ne le pose.

## Vérifications

* Un responsable avec le drapeau enregistre collecte, mortalité, sortie
  d'aliment et mise en ponte ; sans lui, les quatre sont refusées. La
  parité des policies ne voit pas les fonctions `security definer` :
  chacune est éprouvée par un appel réel.
* Il reçoit les alertes adressées au gestionnaire.
* Un gestionnaire ne peut pas porter le drapeau (`check`), ni le poser sur
  quiconque.
* Un responsable ne peut pas poser le drapeau sur un autre responsable.
* Le changement du drapeau laisse une ligne `permission_change`.
* La parité Dart / policies passe pour les trois profils.
