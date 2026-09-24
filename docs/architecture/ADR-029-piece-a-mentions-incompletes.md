# ADR-029 : Une pièce sort même incomplète, et le dit

**Statut** : acceptée
**Date** : 2026-09-24
**Liée à** : [ADR-026](ADR-026-ce-que-voit-l-equipe-wousson.md)

## Contexte

Facture, reçu, bon d'entrée et bon de sortie refusaient de s'émettre tant
que la fiche de l'entreprise n'avait pas ses quatre mentions : raison
sociale, NIF, RCCM, adresse. Le raisonnement tenait : une pièce sans NIF
n'est pas opposable, et elle a pourtant l'air officielle.

Sur le terrain, il bloque. Beaucoup d'exploitations n'ont pas encore de NIF
ni de RCCM. Le client ne peut pas saisir ces mentions lui-même : seule
l'équipe Wousson les écrit. Le client livre ses œufs, doit remettre un
papier, et l'application le lui refuse.

## Décision

**La pièce s'émet toujours.** Chaque mention obligatoire absente est
remplacée par « Xxxxx », et la pièce porte sous l'en-tête la mention
« Mentions légales incomplètes ».

* La **raison sociale** absente est remplacée par le nom d'usage de
  l'organisation, comme avant : l'émetteur reste nommé.
* L'**adresse**, le **NIF** et le **RCCM** absents s'impriment « Xxxxx ».
  L'emplacement reste visible : on voit ce qui manque, au lieu de le taire.
* La mention « Mentions légales incomplètes » est dans la couleur de la
  marque, sous le nom de l'émetteur. Pas de filigrane : le document reste
  lisible et se photocopie.
* L'écran le dit aussi : après l'émission, un message nomme les mentions
  manquantes et à qui les demander.

La numérotation ne change pas. Le numéro vient du serveur au moment où la
vente est confirmée ou le paiement enregistré, pas à l'impression : une
pièce incomplète ne consomme aucun numéro de plus.

## Conséquences

* Une pièce incomplète circule. La mention et les « Xxxxx » empêchent de la
  confondre avec une pièce opposable ; la rendre opposable reste l'affaire
  de la fiche de l'entreprise.
* Si la fiche est complétée plus tard, une nouvelle impression de la même
  pièce sort complète, avec le même numéro.
* La saisie de l'identité légale par le client lui-même reste une question
  ouverte, distincte de celle-ci.
