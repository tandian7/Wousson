# ADR-030 : Ponte se met à jour en direct, et relit le serveur

**Statut** : acceptée
**Date** : 2026-09-24
**Liée à** : [ADR-002](ADR-002-multi-tenancy-rls.md), [ADR-008](ADR-008-supabase-source-unique.md), [ADR-010](ADR-010-suivi-par-periode.md), [ADR-012](ADR-012-alertes-calculees-a-la-demande.md), [ADR-027](ADR-027-le-responsable-distribue-les-gestes.md)

## Contexte

Le responsable suit la ponte ; le gestionnaire la saisit, sur un autre
téléphone (ADR-027). Aujourd'hui, l'écran Ponte du responsable reste sur
les chiffres lus à son ouverture. Il faut tirer vers le bas pour voir la
collecte que le gestionnaire vient d'enregistrer. Le responsable ne le sait
pas, et croit la journée non saisie.

Supabase Realtime fait partie de la pile (`docs/architecture.md`) mais
n'est employé nulle part.

## Décision

**Tant que l'écran Ponte est ouvert, il écoute les changements de sa ferme,
et relit le serveur quand il en arrive un.**

* **Deux tables** : `egg_collections` et `livestock_events`. La seconde
  parce qu'une mortalité ou une mise en ponte change le dénominateur du
  taux de ponte.
* **Un signal, pas une donnée.** Le contenu du message n'est jamais
  affiché ni additionné. Il déclenche une relecture par les mêmes fonctions
  d'agrégat que l'ouverture de l'écran (ADR-010). Il n'existe donc qu'une
  seule façon de compter, celle du serveur, et l'ADR-008 tient : aucun
  état local ne se construit à côté.
* **Une ferme** : filtre `farm_id=eq.<ferme>`. RLS s'applique : Realtime ne
  transmet une insertion ou une modification qu'à qui peut lire la ligne.
* **Regroupé** : plusieurs changements en deux secondes produisent une
  seule relecture.
* **Seulement écran ouvert.** Le canal s'ouvre avec l'écran et se ferme
  avec lui : pas de connexion permanente par appareil.

### Ce qui n'est pas écouté

**L'effacement** (ADR-028). Realtime ne filtre pas un `delete` et ne lui
applique pas RLS : l'écouter obligerait à recevoir les effacements de
toutes les organisations, identifiants compris. Un effacement fait ailleurs
apparaît à la prochaine relecture : changement de période, retour sur
l'écran, geste de rafraîchissement.

### Chaque ouverture relit tout

Realtime complète la relecture, il ne la remplace pas. Les données de Ponte
(chiffres, graphique, carte du jour) vivent dans des providers
`autoDispose` : elles disparaissent avec l'écran. Une nouvelle ouverture
repart de zéro, lit Supabase et ouvre un nouveau canal ; aucun chiffre
d'une visite précédente ne s'affiche, même le temps de la lecture.
`ponte_reopen_test.dart` le vérifie : A ouvre, B efface, A sort et
revient, A voit l'état réel.

### Si le réseau tombe

L'écran le dit : la barre de filtres signale « Mise à jour en direct
interrompue » tant que le canal n'est pas rétabli. À son rétablissement,
l'écran relit une fois, pour rattraper ce qui s'est passé entre-temps.

## Conséquences

* Une migration ajoute les deux tables à la publication
  `supabase_realtime`.
* Chaque écran Ponte ouvert tient une connexion. Le quota Realtime du plan
  Supabase (connexions simultanées, messages par mois) devient une ligne à
  surveiller ; au volume actuel, il est loin.
* Les autres écrans restent à la relecture manuelle. Les ouvrir au direct
  se décide écran par écran, sur le même modèle.
