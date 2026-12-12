# Decisions d'architecture

Une decision structurante est consignee ici **avant** d'etre implementee.

Une ADR acceptee ne se reecrit pas : si la decision change, on en ecrit une
nouvelle qui remplace la precedente, et on marque l'ancienne `remplacee par`.
On ne la supprime jamais -- son raisonnement reste le meilleur point de
depart le jour ou la question se rouvre.

| ADR | Sujet | Statut |
| --- | --- | --- |
| [ADR-001](ADR-001-monorepo.md) | Monorepo unique pour les trois surfaces | accepte |
| [ADR-002](ADR-002-multi-tenancy-rls.md) | Multi-tenancy par colonne et isolation par RLS | accepte |
| [ADR-003](ADR-003-evenements-source-de-verite.md) | Les evenements sont la source de verite | accepte |
| [ADR-004](ADR-004-acces-support-plateforme.md) | L'acces support de la plateforme ne passe pas par RLS | accepte |
| [ADR-005](ADR-005-navigation-par-role.md) | Navigation composee par role, non filtree | accepte |
| [ADR-006](ADR-006-modele-de-lecture-local.md) | SQLite comme source de lecture des ecrans terrain | **remplacee par ADR-008** |
| [ADR-007](ADR-007-navigation-web-groupee.md) | Deux presentations, un registre de routes | accepte |
| [ADR-008](ADR-008-supabase-source-unique.md) | Supabase est la seule source de donnees | accepte |
| [ADR-009](ADR-009-la-ferme-porte-le-cheptel.md) | La ferme porte le cheptel : ni lot, ni batiment | accepte |
| [ADR-010](ADR-010-suivi-par-periode.md) | Suivi par periode : jour, semaine, mois, annee | accepte |
| [ADR-011](ADR-011-le-responsable-saisit-la-collecte.md) | Le responsable saisit la collecte, il ne la corrige pas | **abandonne** |
| [ADR-012](ADR-012-alertes-calculees-a-la-demande.md) | Les alertes se calculent a la demande, pour une seule personne | accepte |
| [ADR-013](ADR-013-deploiement-cloudflare.md) | Deux surfaces statiques sur Cloudflare, un seul backend | accepte |
| [ADR-014](ADR-014-reinitialisation-sans-session.md) | Le mot de passe se change sans ouvrir de session | accepte |
| [ADR-015](ADR-015-saisie-sans-limite-vers-le-passe.md) | La saisie remonte sans limite ; seul demain est ferme | accepte |
| [ADR-016](ADR-016-cloture-mensuelle.md) | La cloture mensuelle fige la periode, pas le statut | accepte |
| [ADR-017](ADR-017-changement-d-adresse-sans-session.md) | Le changement d'adresse se confirme sans ouvrir de session | accepte |
| [ADR-018](ADR-018-reglement-d-abonnement.md) | Seul un webhook signe prolonge un abonnement | accepte |
| [ADR-019](ADR-019-fournisseurs-de-paiement-interchangeables.md) | Un fournisseur de paiement s'ajoute par un adaptateur | accepte |
| [ADR-020](ADR-020-le-gestionnaire-absorbe-l-agent.md) | Le gestionnaire absorbe l'agent terrain | accepte |
| [ADR-021](ADR-021-le-cheptel-se-compte-en-deux-categories.md) | Le cheptel se compte en deux categories : poussin, pondeuse | accepte |
| [ADR-022](ADR-022-deux-langues-francais-et-anglais.md) | Deux langues, le français et l'anglais | accepte |
| [ADR-023](ADR-023-inscription-en-libre-service.md) | L'inscription en libre-service | accepte |
| [ADR-024](ADR-024-le-responsable-peut-aussi-saisir.md) | Le responsable peut aussi saisir | **remplacee par ADR-027** |
| [ADR-025](ADR-025-organisation-de-demonstration.md) | Une organisation de demonstration, en lecture seule | **remplacee par ADR-031** |
| [ADR-026](ADR-026-ce-que-voit-l-equipe-wousson.md) | Ce que voit l'equipe Wousson, et ce qu'elle fait | accepte |
| [ADR-027](ADR-027-le-responsable-distribue-les-gestes.md) | Le responsable distribue les gestes, par blocs | accepte |
| [ADR-028](ADR-028-effacer-une-collecte-ou-une-mortalite.md) | Une collecte ou une mortalite s'efface, et le journal le garde | accepte |
| [ADR-029](ADR-029-piece-a-mentions-incompletes.md) | Une piece sort meme incomplete, et le dit | accepte |
| [ADR-030](ADR-030-ponte-en-direct.md) | Ponte se met a jour en direct, et relit le serveur | accepte |
| [ADR-031](ADR-031-pas-de-demonstration.md) | Pas d'organisation de demonstration | accepte |
| [ADR-032](ADR-032-le-responsable-ouvre-sur-l-accueil.md) | Le responsable ouvre sur l'accueil, qui porte l'argent du mois | accepte |
| [ADR-033](ADR-033-le-responsable-choisit-la-devise.md) | Le responsable choisit la devise, tant que rien n’est chiffré | accepte |
| [ADR-034](ADR-034-stocks-et-sorties-sur-une-page.md) | Stocks réunit l’inventaire et les sorties, et le stock ne passe jamais sous zéro | accepte |
| [ADR-035](ADR-035-accueil-personnalisable.md) | Le responsable compose son accueil, et le choix suit son compte | accepte |
| [ADR-036](ADR-036-l-achat-d-aliment-entre-en-stock.md) | L’achat d’aliment entre en stock par la dépense, et un mouvement se corrige sans s’effacer | accepte |
| [ADR-037](ADR-037-un-arrivage-se-corrige-s-annule-s-efface.md) | Un arrivage se corrige, s’annule ou s’efface, sans que l’effectif passe sous zéro | accepte |
| [ADR-038](ADR-038-stripe-pilote-le-cycle.md) | Stripe pilote le cycle, la base décide de l’accès | **remplacee par ADR-054** |
| [ADR-039](ADR-039-le-compte-se-supprime-depuis-l-application.md) | Le compte se supprime depuis l’application | accepte |
| [ADR-040](ADR-040-pilotage-de-la-plateforme.md) | L’équipe Wousson ouvre sur un tableau de bord | accepte |
| [ADR-041](ADR-041-une-alerte-se-supprime.md) | Une alerte se supprime, lue ou non | accepte |
| [ADR-042](ADR-042-le-responsable-ouvre-ses-fermes.md) | Le responsable ouvre ses fermes | accepte |
| [ADR-043](ADR-043-le-responsable-tient-sa-fiche-entreprise.md) | Le responsable tient sa fiche entreprise | accepte |
| [ADR-044](ADR-044-la-vente-de-reforme-sort-du-cheptel.md) | La vente de réforme sort les bêtes du cheptel | accepte |
| [ADR-045](ADR-045-le-cout-suit-la-consommation.md) | Le coût de l’alvéole et la marge suivent la consommation | accepte |
| [ADR-046](ADR-046-le-stock-d-oeufs.md) | On ne vend pas plus d’œufs qu’il n’en a été ramassé | accepte |
| [ADR-047](ADR-047-la-collecte-deduit-la-ration.md) | La collecte déduit la ration | accepte |
| [ADR-048](ADR-048-le-justificatif-suit-la-depense.md) | Le justificatif suit la dépense | accepte |
| [ADR-049](ADR-049-le-carnet-des-partenaires.md) | Le carnet des partenaires | accepte |
| [ADR-050](ADR-050-la-relance-part-du-telephone.md) | La relance part du téléphone | accepte |
| [ADR-051](ADR-051-les-exports-du-responsable.md) | Les exports du responsable | accepte |
| [ADR-052](ADR-052-saisir-par-whatsapp.md) | Saisir par WhatsApp | accepte |
| [ADR-053](ADR-053-un-oeuf-est-bon-ou-casse.md) | Un œuf est bon ou cassé | accepte |
| [ADR-054](ADR-054-paddle-marchand-de-reference.md) | Paddle, marchand de référence | accepte |
| [ADR-055](ADR-055-le-robot-whatsapp-repond-aux-inconnus.md) | Le robot WhatsApp répond aux inconnus, et passe la main à l’équipe | accepte |
| [ADR-056](ADR-056-saisir-par-message-vocal.md) | Saisir par message vocal | accepte |
| [ADR-057](ADR-057-workers-a-fichiers-statiques.md) | Les deux surfaces passent de Pages à Workers | accepte |
| [ADR-058](ADR-058-abonnement-mensuel-seulement.md) | Abonnement mensuel seulement, plus de formule annuelle | accepte |
| [ADR-059](ADR-059-annuler-une-vente-payee.md) | Annuler une vente annule ses règlements | accepte |

Statuts possibles : `propose`, `accepte`, `remplacee par ADR-xxx`, `abandonne`.

## Ce que ces decisions ont change ensemble

L'ADR-008 et l'ADR-009 ont ete prises le meme jour, et elles se repondent.

L'ADR-008 a retire une couche qui s'interposait entre l'utilisateur et la
verite, et pouvait mentir sans le dire. L'ADR-009 a retire deux niveaux de
modele qui s'interposaient entre l'eleveur et sa ferme, et lui faisaient
declarer des objets dont il ne parle pas.

Dans les deux cas, la question posee etait la meme : **cette couche
gagne-t-elle sa place ?** Une abstraction qui coute une complexite complete
sans tenir sa promesse est plus chere que son absence.

L'ADR-010 est la contrepartie : ce qu'on retire en structure, on le rend en
lecture. Le produit savait dire l'instant ; il sait maintenant dire la duree,
qui est ce qui fait decider.
