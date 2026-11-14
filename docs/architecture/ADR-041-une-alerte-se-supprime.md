# ADR-041 : Une alerte se supprime, lue ou non

**Statut** : acceptée
**Date** : 2026-11-13
**Complète** : [ADR-012](ADR-012-alertes-calculees-a-la-demande.md)

## Contexte

Une alerte se marquait lue, et restait dans la liste. Au bout de quelques
semaines, la boîte d’un gestionnaire porte des dizaines de collectes
manquantes et de stocks bas déjà traités, et celle du jour s’y perd.

Effacer la ligne ne suffit pas. Les alertes sont calculées à la demande
(ADR-012) : `refresh_notifications` ne produit pas une alerte qui existe
déjà. Une collecte manquante se dédoublonne sur son jour ; sa ligne
effacée, le calcul suivant la reproduirait aussitôt.

## Décision

**Chaque membre peut supprimer une alerte de sa boîte, qu’elle soit lue ou
non.** Un bouton par ligne, sans confirmation : une alerte n’est pas une
saisie, et sa condition se relit dans les données.

**La ligne reste en base, masquée.** `notifications.dismissed_at` est
posé, et la policy de lecture ne rend plus la ligne à son destinataire.
Elle continue de servir de garde contre le doublon.

**Supprimer vaut lecture, et tient jusqu’au lendemain.** `read_at` est
posé en même temps. Une alerte lue se reproduit dès que sa condition tient
encore : sans garde, un stock bas signalé lundi et supprimé mercredi
reviendrait à l’instant, daté de mercredi. `refresh_notifications` ne
reproduit donc pas, le jour même, une alerte de stock ou de créance
supprimée ce jour-là, minuit étant celui du fuseau de l’organisation. Elle
revient le lendemain si la condition tient toujours. Pour ne plus être
prévenu, on coupe l’alerte dans ses réglages.

**L’écriture passe par une fonction.** `dismiss_notifications(p_ids)` ne
touche que les lignes de l’appelant. Contrairement au marquage lu, une
liste vide ou absente est refusée : il n’y a pas de « tout supprimer » par
omission. La table reste sans policy d’écriture.

**L’écran attend le serveur.** La ligne ne disparaît qu’une fois la
suppression enregistrée ; si le réseau tombe, l’alerte reste et l’écran
le dit.

## Conséquences

**La table ne se vide pas.** Les lignes supprimées s’y accumulent. Elles
sont petites, et une purge des lignes anciennes pourra se faire plus tard
sans changer ce contrat, à condition de garder celles dont la condition
peut encore se reproduire.

**L’équipe Wousson n’est pas concernée** : elle ne reçoit aucune alerte
(ADR-004).

## Vérifications

* Supprimer l’alerte d’un autre ne supprime rien.
* Une alerte lue et une alerte non lue se suppriment toutes deux.
* La ligne supprimée n’est plus rendue à son destinataire, et le calcul
  suivant ne la reproduit pas.
* Une liste vide ou absente est refusée.
* Le client ne peut pas poser `dismissed_at` lui-même.
