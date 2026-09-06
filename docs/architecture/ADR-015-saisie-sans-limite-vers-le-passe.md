# ADR-015 — La saisie remonte sans limite ; seul demain est fermé

**Statut** : acceptée
**Date** : 2026-09-05
**Remplace** : rien — elle retire la fenêtre posée par la migration `20260903140000_fenetre_de_saisie_unique`
**Liée à** : [ADR-003](ADR-003-evenements-source-de-verite.md), [ADR-010](ADR-010-suivi-par-periode.md)

## Contexte

Toute écriture datée — collecte, cheptel, stock, dépense, vente,
encaissement — passait sous une fenêtre de saisie rétroactive : 92 jours par
défaut, tenue par un déclencheur sur six tables, bornée par le réglage
`organizations.backfill_days`.

Trois mois. C'est ce que voyait l'agent qui ouvrait un calendrier, et c'est
la limite qu'il rencontrait en reprenant le cahier d'une ferme.

Le réglage existait pourtant, et montait à dix ans. Il ne réglait rien en
pratique :

1. **Il est réservé au responsable**, dans *Réglages → Exploitation*. L'agent
   qui bute sur la date ne peut pas le changer, et n'a aucun moyen de savoir
   qu'il existe : le calendrier refuse, sans dire pourquoi ni quoi faire.
2. **Il demande d'ouvrir puis de refermer.** Une reprise d'historique se fait
   sur plusieurs jours, entre deux journées de travail. Personne ne rouvre
   une fenêtre à dix ans le lundi pour la refermer à trois mois le vendredi ;
   ce qui se produit, c'est qu'on l'ouvre en grand et qu'on l'y laisse — et la
   fenêtre ne protège alors plus de rien.
3. **Ce qu'il protégeait n'est pas ce qu'il coûtait.** Il visait la saisie de
   mémoire — reconstituer un mois qu'on n'a pas compté. Mais une base de
   données ne sait pas distinguer une donnée reconstituée d'une donnée
   relevée : elle ne voit qu'une date. Elle refusait donc aussi bien le cahier
   véritable que le souvenir approximatif, et le premier est ce qu'un client
   apporte le jour où il arrive.

Une fenêtre qu'on ouvre en grand pour travailler n'est pas une règle
d'exactitude, c'est un obstacle à la reprise de données.

## Décision

**Aucune date passée n'est refusée. Une date future l'est.**

Le déclencheur ne disparaît pas : il change de règle.
`app.enforce_not_in_future` remplace `app.enforce_backfill_window` sur les
mêmes six tables, avec la même exception d'`update` — une correction qui ne
touche pas la date reste possible, sans quoi une créance ancienne
deviendrait impossible à solder.

Ce qui disparaît :

* la colonne `organizations.backfill_days` et sa contrainte ;
* `app.assert_within_backfill_window` ;
* l'argument `p_backfill_days` de `set_operational_settings`, qui ne règle
  plus que le délai avant retard ;
* le champ `backfill_days` de `current_user_context()`, et avec lui
  `backfillDaysProvider` et `backfillEarliestDay` côté Flutter ;
* la section « Fenêtre de saisie » du panneau *Exploitation*.

## Pourquoi demain reste fermé

On enregistre ce qui a eu lieu. Une vente datée de demain fait apparaître,
dans le sélecteur de période ([ADR-010](ADR-010-suivi-par-periode.md)), un
mois qui n'a pas commencé ; une collecte datée de demain fausse le taux de
ponte de deux journées à la fois. Et rien ne distingue une date future
volontaire d'une faute de frappe, puisque la première n'a aucun usage.

Cette borne existait déjà — `lastDate: aujourd'hui` dans chaque calendrier —
mais **seulement à l'écran**. Un appel direct à l'API posait une collecte en
2030 sans que rien ne l'arrête. C'est le même défaut que celui qui avait fait
passer la fenêtre côté serveur, et c'est la priorité 1 du projet : le
déclencheur la tient désormais, l'écran ne fait que l'annoncer plus tôt.

## Conséquences

**L'agent saisit sans limite vers le passé.** Un oubli d'il y a six mois se
rattrape ; un cahier tenu depuis 2018 se porte en entier, du cheptel aux
dépenses, sans qu'un responsable ait à ouvrir quoi que ce soit.

**Une date passée fausse est acceptée, et c'est ce qu'on accepte.** Une vente
saisie 2016 pour 2026 entrera, et l'année 2016 apparaîtra dans le sélecteur
de période. Trois choses la rattrapent, et aucune n'est la fenêtre : la
lecture par période la rend visible dès qu'on regarde l'année, l'audit
conserve qui a écrit et quand (`created_by`, `created_at`, jamais la date
déclarée), et la ligne se corrige.

**Le calendrier garde un plancher.** `showDatePicker` exige une première
date : il n'existe pas de calendrier sans début. `woussonCalendarFloor`
(1<sup>er</sup> janvier 2000) est la borne d'un widget, pas une règle métier —
le serveur, lui, n'en a plus. Elle vit dans `wousson_date_field.dart`, à côté
du champ qui l'applique.

**Le panneau *Exploitation* ne porte plus qu'un réglage**, le délai avant
retard. Il reste un panneau : la question qu'il pose — à partir de quand un
impayé est en retard — n'a pas de bonne réponse universelle, contrairement à
celle qu'on retire.

**Un client déjà installé qui n'a pas été mis à jour** lit un contexte sans
`backfill_days` et retombe sur son défaut de 92 jours : ses calendriers
restent bornés à trois mois, mais il n'échoue pas. Le seul écran qui casse
est *Réglages → Exploitation* d'un responsable sur un ancien build, dont
l'appel porte un argument que la fonction n'a plus.

## Ce qui ferait revenir sur cette décision

Pas le retour d'une fenêtre glissante : elle a été essayée, et c'est elle
qu'on retire. Ce qui la remplacerait est **la clôture d'exercice** — figer une
période une fois qu'elle est arrêtée, comptée et déclarée, et n'autoriser
au-delà qu'une écriture d'ajustement tracée.

C'est une autre règle, et une meilleure : elle protège ce qui a été arrêté
au lieu d'interdire ce qui ne l'a jamais été. Elle suppose une notion de
période close, un rôle qui la prononce, et une trace des ajustements. Elle se
décidera en ADR le jour où un client la demandera.
