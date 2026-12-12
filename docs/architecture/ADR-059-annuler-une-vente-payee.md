# ADR-059 : Annuler une vente annule ses règlements

**Statut** : acceptée
**Date** : 2026-12-12
**Amende** : [ADR-016](ADR-016-cloture-mensuelle.md) (« contre-passer les règlements avant de sortir une vente des comptes »)
**Liée à** : [ADR-027](ADR-027-le-responsable-distribue-les-gestes.md), [ADR-044](ADR-044-la-vente-de-reforme-sort-du-cheptel.md), [ADR-049](ADR-049-le-carnet-des-partenaires.md)

## Contexte

La recette du 12 décembre 2026 a voulu annuler la vente d’une poule de
réforme, payée comptant. `PATCH /sales` a rendu une erreur 400 et la vente est
restée « Payée ».

La cause est une règle de l’ADR-016 : `app.guard_sale_covers_payments` refuse
de sortir des comptes une vente qui porte de l’argent encaissé, et demande de
« contre-passer les règlements d’abord ». Or l’application n’a jamais offert de
contre-passer un règlement. Depuis l’ADR-049, `record_sale` écrit le règlement
avec la vente dès qu’elle est payée : toute vente comptant était donc
impossible à annuler.

La garde protège un invariant juste : aucun argent ne doit rester rattaché à
une vente que plus aucun total ne compte. Ce qui manquait, c’est un geste qui
le respecte.

## Décision

**Annuler une vente annule, dans la même transaction, la vente et ses
règlements confirmés.** La fonction `public.cancel_sale(p_sale_id)` passe
d’abord chaque règlement confirmé en `cancelled`, puis la vente. La garde de
l’ADR-016 ne change pas : au moment où la vente sort des comptes, plus aucun
argent confirmé ne lui est rattaché. Les encaissements et la créance se
recalculent d’eux-mêmes : ils ne lisent que les lignes confirmées.

| Règle | Où elle est tenue |
| --- | --- |
| Le bloc Ventes et l’accès à la ferme, comme l’annulation directe | `app.require_farm_duty(ferme, 'sales')` |
| Mois clos refusé, pour la vente comme pour chaque règlement | déclencheurs de clôture existants (ADR-016) |
| Abonnement échu refusé | déclencheurs d’abonnement existants |
| Une vente de réforme rend ses bêtes | `sales_sync_culling`, inchangé (ADR-044) |
| Une vente contre-passée (`reversed`) ne s’annule pas | la fonction |

**Rien ne s’efface.** Vente et règlements restent en base, barrés. Chaque
changement de statut d’une vente ou d’un règlement laisse une ligne dans
`audit_log`, avec la ligne d’avant.

**Idempotente, et sûre à deux appareils.** La fonction verrouille la ligne de
la vente avant de lire quoi que ce soit. Le second appel attend, puis trouve
une vente déjà annulée et rend la même réponse, marquée `already_cancelled`,
sans rien écrire.

### Rétablir ne rétablit pas les règlements

Rétablir une vente annulée la remet dans les comptes, sans ses règlements :
elle redevient due, et l’argent se ressaisit s’il a réellement été reçu. Le
geste inverse, qui ferait revivre des règlements choisis, demanderait de
savoir lesquels ont été annulés avec la vente et lesquels l’étaient déjà. Un
encaissement ressaisi à la main est vrai ; un encaissement ressuscité peut ne
plus l’être.

## Les neuf questions

| Question | Réponse |
| --- | --- |
| Multi-tenant | La fonction vérifie la ferme et le bloc de l’appelant ; les lignes touchées sont celles de la vente. |
| Idempotent | Un second appel sur une vente annulée ne fait rien et le dit. |
| RLS | Fonction `security definer` sur le modèle de `record_sale` : elle vérifie elle-même les droits que les policies vérifiaient. |
| Web / Android / iOS | Le dépôt des ventes appelle la RPC ; l’écran affiche tout refus. |
| Testable | `supabase/tests/annuler-une-vente.test.mjs`, en transaction annulée. |
| Auditable | Un changement de statut de vente ou de règlement s’inscrit dans `audit_log`. |
| Abonnements | Les déclencheurs existants refusent sous abonnement échu. |
| Réseau tombé | L’écran affiche l’échec ; la vente reste affichée telle quelle. Un nouvel essai est sans danger. |
| Deux appareils | Verrou sur la vente ; le second relit l’état laissé par le premier. |
