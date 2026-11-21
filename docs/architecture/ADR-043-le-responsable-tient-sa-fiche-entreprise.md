# ADR-043 : Le responsable tient sa fiche entreprise

**Statut** : acceptée
**Date** : 2026-11-19
**Complète** : [ADR-029](ADR-029-piece-a-mentions-incompletes.md)
**Liée à** : [ADR-026](ADR-026-ce-que-voit-l-equipe-wousson.md)

## Contexte

La raison sociale, le NIF, le RCCM et l’adresse figurent en tête de chaque
pièce. Ils étaient réservés à l’équipe Wousson, au motif qu’un NIF corrigé
après coup rendrait fausses les pièces déjà imprimées.

L’équipe ne voit plus les fermes de ses clients (ADR-026). Les factures de
l’essai du 18 novembre 2026 portaient donc « Xxxxx », et le message
renvoyait vers « Wousson », que rien dans l’application ne permettait de
joindre pour cela.

## Décision

**Le responsable remplit et corrige la fiche dans Paramètres, rubrique
Entreprise.** Huit champs : raison sociale, forme juridique, NIF, RCCM, régime
fiscal, adresse, téléphone, adresse électronique.

**L’écriture passe par `update_legal_identity`.** Elle vérifie le rôle, les
longueurs, le téléphone et l’adresse électronique, et répond en français.
Un champ vidé redevient une mention absente : la pièce suivante l’imprime
« Xxxxx » (ADR-029). `organizations_update` reste réservée à la plateforme.

**Le journal remplace l’interdiction.** Chaque changement passe par
`organizations_audit`, avec l’ancienne valeur, la nouvelle, l’auteur et
l’heure. Pour savoir quel NIF portait la facture de mars, on lit ce journal.

**Le message de la pièce change.** Il nomme ce qui manque et renvoie à
Paramètres, rubrique Entreprise.

## Conséquences

* Une pièce déjà émise se réimprime avec la fiche du jour. Le journal permet
  de retrouver la fiche d’alors. Figer l’en-tête dans chaque pièce sera à
  décider si une banque ou la DGI l’exige.
* La console plateforme garde son propre accès, pour le support accordé par le
  client.

## Vérifications

`supabase/tests/retours-essai.test.mjs` vérifie le refus pour un
gestionnaire, le refus d’une adresse mal formée, l’enregistrement et la
trace dans `audit_log`.
