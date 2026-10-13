# ADR-035 : Le responsable compose son accueil, et le choix suit son compte

**Statut** : acceptée
**Date** : 2026-10-13
**Liée à** : [ADR-008](ADR-008-supabase-source-unique.md), [ADR-032](ADR-032-le-responsable-ouvre-sur-l-accueil.md)

## Contexte

L’accueil du responsable (ADR-032) montre neuf cartes dans un ordre fixe :
quatre indicateurs (œufs, ponte, effectif, marge), puis la courbe de
production, l’argent du mois, ce qui est à surveiller, le coût par alvéole
et l’activité récente. Toutes les fermes ne regardent pas la même chose en
premier. Un éleveur qui vend tout à un seul grossiste n’a que faire de
l’argent en tête de page ; un autre ouvre l’application pour la marge et
rien d’autre.

## Décision

**Un bouton « Personnaliser » sur l’accueil ouvre la liste des neuf cartes.**
Chacune s’affiche ou se masque, et se déplace par glisser-déposer. « Rétablir »
revient à l’ordre d’origine. Il faut au moins une carte visible.

**La mise en page suit l’ordre choisi.** Les cartes se rangent ligne par
ligne, dans l’ordre, sur quatre colonnes au-delà de 1100 px, deux en dessous,
une sur téléphone. La courbe de production occupe deux colonnes et
l’activité trois, comme aujourd’hui. Une ligne incomplète s’étire pour rester
pleine. L’ordre par défaut redonne exactement l’accueil actuel.

**Le choix vit dans le compte, pas sur l’appareil.** Une table
`home_layouts`, une ligne par utilisateur et par organisation : l’ordre des
cartes et celles qui sont masquées. Le même accueil sur téléphone et sur
ordinateur. L’application ne parle qu’à Supabase (ADR-008), et
`shared_preferences` reste réservé à la langue de l’écran de connexion.

**L’écriture passe par une fonction, la lecture par RLS.** Comme pour les
réglages d’alerte, `set_home_layout` écrit la ligne de l’appelant dans son
organisation active, et refuse une carte inconnue ou répétée. Une policy
`select` ne laisse lire que sa propre ligne. Aucune policy d’écriture.

**Une carte nouvelle apparaît d’elle-même.** Une carte absente de la liste
enregistrée s’ajoute à la fin, visible. Un nom de carte que l’application ne
connaît plus est ignoré.

## Ce que cette décision ne fait pas

Elle ne change aucun chiffre et n’ajoute aucun indicateur : elle range ceux
qui existent. Elle ne concerne que l’accueil du responsable.

## Les neuf questions

| Question | Réponse |
| --- | --- |
| Multi-tenant | `organization_id` sur la ligne, organisation active de l’appelant. |
| Idempotent | Une ligne par `(user_id, organization_id)`, écrite par `on conflict do update`. |
| RLS | Lecture de sa seule ligne ; écriture par la fonction seulement. |
| Web / Android / iOS | Une feuille Flutter, glisser-déposer natif sur les trois. |
| Testable | Fonction et policy testées en transaction annulée ; mise en page en tests de widgets. |
| Auditable | Sans objet : une préférence d’affichage, pas une donnée de gestion. |
| Abonnements | Sans effet : ranger son accueil reste permis en lecture seule. |
| Réseau tombé | L’enregistrement échoue et le dit ; l’accueil garde la disposition précédente. Une lecture échouée affiche l’ordre par défaut. |
| Deux appareils | Le dernier enregistrement l’emporte ; chaque appareil relit la ligne à l’ouverture. |
