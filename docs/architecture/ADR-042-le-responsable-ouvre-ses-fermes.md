# ADR-042 : Le responsable ouvre ses fermes

**Statut** : acceptée
**Date** : 2026-11-19
**Revient sur** : la migration `20260901080738_l_ouverture_de_ferme_appartient_a_wousson`
**Liée à** : [ADR-023](ADR-023-inscription-en-libre-service.md), [ADR-026](ADR-026-ce-que-voit-l-equipe-wousson.md)

## Contexte

Le 1er septembre 2026, l’ouverture d’une ferme avait été retirée au
responsable : une ferme neuve devait être « mise en service » par l’équipe
Wousson, depuis sa console.

Deux décisions ont depuis retiré l’équipe du chemin. Le client crée seul
son compte, son organisation et sa première ferme (ADR-023). L’équipe ne voit
plus les fermes de ses clients (ADR-026). La seconde ferme n’avait donc plus
personne pour l’ouvrir. L’essai du 18 novembre 2026 l’a cherchée, et
l’application lui a répondu « Aucune autre ferme dans votre organisation ».

## Décision

**Le responsable ouvre une ferme depuis l’écran Fermes.** Il lui suffit d’un
nom et, s’il le souhaite, d’une localité. Aucun supplément de prix.

**Le geste passe par une fonction, pas par une policy.**
`create_farm(organization_id, name, operation_id, location)` vérifie le
rôle, l’abonnement (lecture seule à échéance), l’unicité du nom dans
l’organisation sans tenir compte de la casse, et rejoue sans doublon grâce à
`farms.creation_operation_id`. `farms_insert` reste réservée à la plateforme.

**La ferme naît vide, et l’écran enchaîne.** Elle devient la ferme courante et
l’application ouvre le Cheptel, où s’enregistre l’effectif de départ. La
crainte de 2026-09-01 (une ferme vide fausse les moyennes) ne tient plus :
chaque indicateur se lit par ferme, et une ferme sans pondeuse ne réclame
aucune collecte (migration `20261119100000`).

**`farms.create` rejoint la matrice du responsable.** La sonde de parité
appelle la fonction.

## Conséquences

* Un gestionnaire n’ouvre pas de ferme ; il y est rattaché par le
  responsable, depuis Utilisateurs.
* Fermer une ferme reste un geste à décider. Ce n’est pas l’objet de cette
  ADR.

## Vérifications

`supabase/tests/retours-essai.test.mjs` vérifie l’ouverture, le rejeu, le
nom déjà pris et le refus pour un gestionnaire ou pour une autre organisation.
