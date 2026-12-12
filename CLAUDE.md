# Wousson

SaaS B2B commercial de gestion de fermes avicoles (pondeuses). Produit payant, multi-tenant, destiné à la Guinée et à l'Afrique de l'Ouest.

**L'application ne parle qu'à Supabase.** Aucune base locale, aucune file de synchronisation : voir [ADR-008](docs/architecture/ADR-008-supabase-source-unique.md), qui explique pourquoi l'offline a été retiré et à quelles conditions il reviendra.

Ce n'est pas un prototype. Tout code écrit ici est du code de production susceptible de vivre plusieurs années.

## Les trois surfaces

| Surface | Stack | Rôle |
| --- | --- | --- |
| Application | Flutter (Web, Android, iOS), une seule base de code | Produit métier |
| Site public | Next.js, TypeScript, Tailwind | SEO, marketing, guide, centre d'aide, informations légales |
| Backend | Supabase (PostgreSQL, Auth, Storage, Realtime, Edge Functions, RLS) | Source de vérité |

Jamais trois applications séparées pour Web, Android et iOS. Jamais de système d'authentification parallèle à Supabase Auth.

## Ordre de priorité (non négociable)

1. Exactitude des données
2. Sécurité
3. Intégrité financière
4. Multi-tenancy
5. Maintenabilité
6. Performance
7. UX
8. Nouvelles fonctionnalités

Une fonctionnalité spectaculaire qui peut perdre des données est un échec.

*L'offline occupait le troisième rang. Il a été retiré du produit (ADR-008) et n'est donc plus une priorité à arbitrer. Son retour se décidera par un ADR, et il retrouvera alors sa place dans cette liste.*

## Les 9 questions avant toute fonctionnalité

1. Est-ce multi-tenant ?
2. Est-ce idempotent ?
3. Est-ce sécurisé par RLS ?
4. Est-ce compatible Web, Android et iOS ?
5. Est-ce testable ?
6. Est-ce auditable si nécessaire ?
7. Est-ce compatible avec les abonnements et les permissions ?
8. Que se passe-t-il si le réseau tombe ? — l'écran doit le **dire**, jamais l'inventer ni faire semblant d'avoir enregistré.
9. Que se passe-t-il si deux appareils font la même opération ?

Une fonctionnalité n'est pas terminée tant que les points pertinents ne sont pas traités.

## Interdits absolus

* Logique métier dans les widgets.
* Accès direct à la base depuis l'UI.
* Contourner ou désactiver RLS.
* `service_role key` Supabase ou tout secret embarqué dans le client.
* Frontend traité comme couche de sécurité ou comme source de vérité d'un abonnement.
* Dupliquer une feature parce que la plateforme change.
* Modifier une migration déjà appliquée en production (créer une nouvelle migration).
* Coupler le cœur métier directement à un fournisseur de paiement.
* Valeurs visuelles codées en dur dans les pages.
* `if (user.role == '...')` dispersé dans le code.

Si une solution temporaire est indispensable, la marquer : `TODO(PRODUCTION): raison + ce qu'il faut faire`.

## Avant de modifier le code

1. Comprendre l'architecture existante.
2. Identifier les modules concernés.
3. Vérifier les modèles et migrations existants.
4. Vérifier les règles RLS concernées.
5. Vérifier ce que l'écran affiche quand le réseau tombe.
6. Vérifier les impacts Web, Android et iOS.
7. Vérifier les tests existants.
8. Implémenter la solution la plus simple compatible avec l'architecture.

Ne pas réécrire une partie importante du projet sans nécessité. Ne pas ajouter une dépendance si une dépendance existante résout proprement le problème.

## Documentation détaillée

| Fichier | Contenu |
| --- | --- |
| `docs/architecture.md` | Vue d'ensemble, stack complète, structure Flutter, responsive |
| `docs/roles-access.md` | Les 3 rôles, matrice d'accès, scope, permissions dans le code |
| `docs/database.md` | Modèle multi-tenant, RLS, audit, événements, performance |
| `docs/indicateurs.md` | Suivi par période : jour, mois, année |
| `docs/offline-sync.md` | **Historique.** Ce qui existait avant l'ADR-008, et ce qu'un retour de l'offline devra traiter |
| `docs/finance-billing.md` | Finances, statuts, abonnements, paiements, storage |
| `docs/design-system.md` | Tokens, composants, palette, typographie |
| `docs/workflow.md` | Git, CI/CD, versions, feature flags, tests, observabilité |
| `docs/deploiement.md` | Mise en production : clés, DNS, Cloudflare, SMTP, secrets |
| `docs/security/environment-variables.md` | Variables publiques, secrets, `.env`, secrets CI |
| `docs/architecture/` | Décisions d'architecture (ADR) |
| `docs/agents/` | Suivi des tickets, labels de triage, docs de domaine : ce que les skills lisent |
| `wousson-logo/README.md` | Construction de la marque, palette, interdits |

`docs/sources/` conserve les documents d'origine, antérieurs au changement de nom. Ils sont historiques et **ne font pas autorité** : en cas d'écart, les fichiers ci-dessus l'emportent.

## Domaine métier

Cheptel, arrivages, mortalités, réformes, production d'œufs, collectes quotidiennes, stocks, consommation d'aliment, dépenses, ventes, créances, justificatifs, indicateurs, marges, utilisateurs et permissions, plusieurs fermes par organisation.

**La ferme est l'unité de gestion.** Il n'y a ni lot ni bâtiment : ce niveau ne correspondait pas au terrain et obligeait à créer trois objets avant qu'un œuf puisse être enregistré. Voir [ADR-009](docs/architecture/ADR-009-la-ferme-porte-le-cheptel.md).

**Elle compte deux populations : poussins et pondeuses.** La catégorie est un attribut de l'animal, porté par chaque événement de cheptel — pas un objet à créer. Voir [ADR-021](docs/architecture/ADR-021-le-cheptel-se-compte-en-deux-categories.md).

Règles métier fondatrices :

* Une collecte d'œufs par jour et par ferme. Aucune contrainte d'horaire : le gestionnaire ramasse quand il ramasse. Saisie en alvéoles de 30 œufs plus les œufs à l'unité.
* Taux de ponte = œufs produits / **pondeuses** présentes x 100. Les poussins ne sont jamais au dénominateur.
* Effectif actuel = effectif initial + arrivages - mortalités - réformes, **par catégorie**. Calculé depuis les événements, jamais stocké comme source de vérité.
* Un poussin devient pondeuse par un geste de mise en ponte, jamais par son âge. La somme des bêtes ne change pas, seule la catégorie change.
* Taux de mortalité = morts / (effectif en début de période + entrées de la période), par catégorie. Un dénominateur pris au seul début de période vaut zéro le mois où les poussins arrivent.
* Consommation d'aliment déductible automatiquement d'un ratio (par exemple 120 g/jour/poule). Chaque article d'aliment déclare la catégorie qu'il nourrit et sa ration.
* Coût de production réel par alvéole et marge nette accessibles en moins de trois clics. L'alvéole ne porte que les dépenses pondeuses et communes ; l'élevage des poussins s'affiche à côté.
* Tout se lit par période : jour, mois, année. Une période sans donnée existe et vaut zéro — elle ne disparaît pas du tableau.

---

# Ce qui existe déjà

Le socle est posé. Ne pas le réinventer : le prolonger.

## Décisions structurantes prises

| ADR | Ce qu'elle fixe |
| --- | --- |
| [ADR-001](docs/architecture/ADR-001-monorepo.md) | Monorepo unique, `apps/app` + `apps/web` + `supabase` |
| [ADR-002](docs/architecture/ADR-002-multi-tenancy-rls.md) | `organization_id` sur chaque table, isolation par RLS, fonctions `app.*` |
| [ADR-003](docs/architecture/ADR-003-evenements-source-de-verite.md) | Aucun agrégat stocké, l'effectif initial est un événement `arrival` |
| [ADR-004](docs/architecture/ADR-004-acces-support-plateforme.md) | `platform_admin` n'a aucun accès RLS aux données métier |
| [ADR-005](docs/architecture/ADR-005-navigation-par-role.md) | Navigation composée par rôle : 4 ou 5 onglets, filtrés par permission |
| ~~[ADR-006](docs/architecture/ADR-006-modele-de-lecture-local.md)~~ | *Remplacée par l'ADR-008.* Miroir SQLite pour l'agent terrain |
| [ADR-007](docs/architecture/ADR-007-navigation-web-groupee.md) | Deux présentations, un registre : sidebar groupée au-delà de 1200 px |
| [ADR-008](docs/architecture/ADR-008-supabase-source-unique.md) | L'application ne parle qu'à Supabase. Ni base locale, ni file |
| [ADR-009](docs/architecture/ADR-009-la-ferme-porte-le-cheptel.md) | La ferme porte l'effectif et la production. Ni lot, ni bâtiment |
| [ADR-010](docs/architecture/ADR-010-suivi-par-periode.md) | Jour, mois, année. Agrégats calculés, jamais stockés |
| ~~[ADR-011](docs/architecture/ADR-011-le-responsable-saisit-la-collecte.md)~~ | *Abandonnee.* La collecte n'est pas partagee avec le responsable |
| [ADR-012](docs/architecture/ADR-012-alertes-calculees-a-la-demande.md) | Alertes produites par le client, pour lui seul. Un seul canal : l'application |
| [ADR-013](docs/architecture/ADR-013-deploiement-cloudflare.md) | Deux surfaces statiques sur Cloudflare, publiées par la CI. Supabase reste le seul backend. Hébergement Pages remplacé par l'ADR-057 |
| [ADR-014](docs/architecture/ADR-014-reinitialisation-sans-session.md) | Le mot de passe se change côté serveur. Un lien de courriel n'ouvre plus de session |
| [ADR-015](docs/architecture/ADR-015-saisie-sans-limite-vers-le-passe.md) | La saisie remonte sans limite vers le passé. Seule une date future est refusée |
| [ADR-016](docs/architecture/ADR-016-cloture-mensuelle.md) | La clôture mensuelle fige la période, pas le statut. Aucune réouverture |
| [ADR-017](docs/architecture/ADR-017-changement-d-adresse-sans-session.md) | Le changement d'adresse se confirme côté serveur. Un lien de courriel n'ouvre plus de session |
| [ADR-018](docs/architecture/ADR-018-reglement-d-abonnement.md) | Le client demande une référence, la fait voyager avec son argent, et seul un webhook signé prolonge l'abonnement |
| [ADR-019](docs/architecture/ADR-019-fournisseurs-de-paiement-interchangeables.md) | Un fournisseur de paiement s'ajoute par un adaptateur et une ligne. Le cœur n'en connaît aucun |
| [ADR-020](docs/architecture/ADR-020-le-gestionnaire-absorbe-l-agent.md) | L'agent terrain disparaît. Le gestionnaire reprend collecte, mortalité et sortie d'aliment |
| [ADR-021](docs/architecture/ADR-021-le-cheptel-se-compte-en-deux-categories.md) | Poussin ou pondeuse sur chaque événement. Le taux de ponte ne compte que les pondeuses |
| [ADR-022](docs/architecture/ADR-022-deux-langues-francais-et-anglais.md) | Français par défaut, anglais en plus. Le compte porte la langue ; le site anglais vit sous `/en`, mêmes chemins |
| [ADR-023](docs/architecture/ADR-023-inscription-en-libre-service.md) | Le client crée lui-même son compte et son organisation, en essai de quatorze jours. Aucun lien de courriel n'ouvre de session |
| ~~[ADR-024](docs/architecture/ADR-024-le-responsable-peut-aussi-saisir.md)~~ | *Remplacée par l'ADR-027, avant tout déploiement.* Un drapeau pour que le responsable saisisse |
| ~~[ADR-025](docs/architecture/ADR-025-organisation-de-demonstration.md)~~ | *Remplacée par l'ADR-031.* Une organisation de démonstration, lisible par tout compte |
| [ADR-026](docs/architecture/ADR-026-ce-que-voit-l-equipe-wousson.md) | L'équipe voit le compte et l'usage, jamais la ferme. Le support s'accorde par le client, la suppression se demande |
| [ADR-027](docs/architecture/ADR-027-le-responsable-distribue-les-gestes.md) | Le responsable attribue à chaque membre des blocs de gestes : collecte, stocks, ventes, dépenses. Le rôle garde la lecture et la décision |
| [ADR-028](docs/architecture/ADR-028-effacer-une-collecte-ou-une-mortalite.md) | La collecte et la mortalité s’effacent réellement, mois ouvert, et `audit_log` garde ce qui a été effacé |
| [ADR-029](docs/architecture/ADR-029-piece-a-mentions-incompletes.md) | Une pièce s’émet même incomplète : « Xxxxx » à la place de la mention, et « Mentions légales incomplètes » sous l’en-tête |
| [ADR-030](docs/architecture/ADR-030-ponte-en-direct.md) | L’écran Ponte écoute Realtime sur sa ferme et relit le serveur ; le message n’est qu’un signal, jamais une donnée affichée |
| [ADR-032](docs/architecture/ADR-032-le-responsable-ouvre-sur-l-accueil.md) | Le responsable ouvre sur l’accueil, qui porte l’argent du mois ; puis Cheptel, Ponte, Argent. Pas d’onglet Collecte chez lui |
| [ADR-033](docs/architecture/ADR-033-le-responsable-choisit-la-devise.md) | Le responsable choisit la devise parmi GNF, XOF, XAF, EUR, USD, tant qu’aucun montant n’est enregistré. Rien n’est jamais converti |
| [ADR-034](docs/architecture/ADR-034-stocks-et-sorties-sur-une-page.md) | Stocks réunit l’inventaire et l’historique des sorties sur une page. PostgreSQL refuse toute sortie qui rendrait un stock négatif |
| [ADR-035](docs/architecture/ADR-035-accueil-personnalisable.md) | Le responsable choisit les cartes de son accueil et leur ordre. Le choix vit dans son compte, pas sur l’appareil |
| [ADR-036](docs/architecture/ADR-036-l-achat-d-aliment-entre-en-stock.md) | L’achat d’aliment entre en stock par sa dépense, dans une transaction. Un mouvement se corrige ou s’annule par un mouvement lié, jamais en s’effaçant |
| [ADR-037](docs/architecture/ADR-037-un-arrivage-se-corrige-s-annule-s-efface.md) | Un arrivage se modifie, s’annule (barré, hors calculs) ou s’efface. La mise en place se modifie seulement. PostgreSQL refuse tout geste qui fait passer l’effectif sous zéro |
| ~~[ADR-038](docs/architecture/ADR-038-stripe-pilote-le-cycle.md)~~ | *Remplacée par l’ADR-054.* Stripe prélève, relance et résilie ; seule une facture payée avance la période. Sept jours de grâce, résiliation par le portail, paiement sur le Web seulement |
| [ADR-039](docs/architecture/ADR-039-le-compte-se-supprime-depuis-l-application.md) | Un membre ferme son compte depuis l’application : le nom reste sur ses saisies, le reste part. Une organisation supprimée à la demande emporte ses comptes |
| [ADR-040](docs/architecture/ADR-040-pilotage-de-la-plateforme.md) | L’administrateur Wousson ouvre sur un tableau de bord : clients, abonnements, ventes, usage. Des comptages et ses propres encaissements, jamais une valeur de ferme |
| [ADR-041](docs/architecture/ADR-041-une-alerte-se-supprime.md) | Chaque membre supprime une alerte, lue ou non. La ligne reste en base, masquée, pour que le calcul suivant ne la reproduise pas |
| [ADR-042](docs/architecture/ADR-042-le-responsable-ouvre-ses-fermes.md) | Le responsable ouvre ses fermes par `create_farm`. La ferme naît vide et l’écran enchaîne sur le cheptel |
| [ADR-043](docs/architecture/ADR-043-le-responsable-tient-sa-fiche-entreprise.md) | Le responsable tient la fiche entreprise des pièces. Le journal d’audit remplace l’interdiction |
| [ADR-044](docs/architecture/ADR-044-la-vente-de-reforme-sort-du-cheptel.md) | La vente de réforme porte son nombre de bêtes et écrit la réforme dans la même transaction |
| [ADR-045](docs/architecture/ADR-045-le-cout-suit-la-consommation.md) | L’aliment pèse quand il sort du stock, au coût moyen pondéré. L’achat est du stock ; la caisse se lit à part |
| [ADR-046](docs/architecture/ADR-046-le-stock-d-oeufs.md) | On ne vend pas plus d’œufs qu’il n’en a été ramassé. Le stock se calcule ; PostgreSQL refuse la vente qui le rend négatif |
| [ADR-047](docs/architecture/ADR-047-la-collecte-deduit-la-ration.md) | La collecte du jour sort la ration de chaque aliment pondeuse, sauf saisie déjà faite. Plafonnée au stock, elle ne refuse jamais la collecte |
| [ADR-048](docs/architecture/ADR-048-le-justificatif-suit-la-depense.md) | Le justificatif suit les droits de sa dépense, ferme comprise. Il s’ajoute toujours, se retire mois ouvert, cinq au plus, 3 Mo chacun. Une dépense annulée le garde |
| [ADR-049](docs/architecture/ADR-049-le-carnet-des-partenaires.md) | Une fiche par partenaire, à l’organisation. La saisie rattache et copie ; une vente à crédit nomme son client ; rattacher se fait même mois clos |
| [ADR-050](docs/architecture/ADR-050-la-relance-part-du-telephone.md) | Le message part du téléphone de l’utilisateur, composé par Wousson. Chaque relance ouverte laisse une trace ; le montant vient du serveur |
| [ADR-051](docs/architecture/ADR-051-les-exports-du-responsable.md) | Le responsable exporte les écritures d’une période en CSV, le bilan du mois et le relevé d’un client en PDF. Tout se compose sur l’appareil |
| [ADR-052](docs/architecture/ADR-052-saisir-par-whatsapp.md) | Le membre relie son numéro par un code qu’il renvoie lui-même ; la conversation est guidée et confirmée ; la fonction Edge écrit au nom du membre, sous RLS |
| [ADR-053](docs/architecture/ADR-053-un-oeuf-est-bon-ou-casse.md) | Un œuf ramassé est bon ou cassé : les œufs sales disparaissent. Retrait en deux migrations, la colonne tombe une fois la nouvelle version en ligne |
| [ADR-054](docs/architecture/ADR-054-paddle-marchand-de-reference.md) | Paddle, Merchant of Record, seul moyen de paiement (cartes). Seul un webhook signé avance la période ; `has_active_access` est la seule source de vérité de l’accès. Stripe, PayPal et Orange Money sortent en deux temps |
| [ADR-055](docs/architecture/ADR-055-le-robot-whatsapp-repond-aux-inconnus.md) | Le robot WhatsApp répond aux inconnus avec un menu et des mots-clés, et passe la main à l’équipe |
| [ADR-056](docs/architecture/ADR-056-saisir-par-message-vocal.md) | Le membre peut saisir par message vocal ; la saisie comprise attend sa confirmation |
| [ADR-057](docs/architecture/ADR-057-workers-a-fichiers-statiques.md) | Les deux surfaces passent de Pages à deux Workers sans script, qui ne servent que des fichiers. La CI vérifie toujours avant de publier ; les domaines se rattachent hors du jeton |
| [ADR-058](docs/architecture/ADR-058-abonnement-mensuel-seulement.md) | Abonnement mensuel seulement (22 € HT) : plus de formule annuelle. Le tarif annuel est désactivé en base, `year` est refusé au checkout. Amende l’ADR-054 |
| [ADR-059](docs/architecture/ADR-059-annuler-une-vente-payee.md) | Annuler une vente annule, dans la même transaction, ses règlements confirmés, avec audit. Mois clos refusé ; une réforme rend ses bêtes ; rétablir ne rétablit pas les règlements. Amende l’ADR-016 |

Une décision structurante nouvelle s'écrit en ADR **avant** d'être implémentée.

## Couches en place

| Emplacement | Rôle |
| --- | --- |
| `supabase/migrations/` | 86 migrations : 35 tables, 5 vues calculées, 77 policies. Une migration appliquée ne se modifie pas |
| `supabase/tests/` | 1459 vérifications, tout en transaction annulée. Plus 31 en authentification HTTP réelle, et 25 sur le changement d'adresse — la seule suite qui écrit, faute de pouvoir annuler GoTrue |
| `apps/app/lib/core/permissions/` | `access.can('production.create')`. Aucun test de rôle ailleurs |
| `apps/app/lib/features/insights/` | Suivi par période, branché sur les fonctions d'agrégat PostgreSQL |
| `apps/app/lib/features/finance/` | Dépenses, ventes, encaissements, créances, bilan mensuel et clôture (ADR-016) |
| `apps/app/lib/features/billing/` | Abonnement du client : référence de règlement, moyens de paiement, historique (ADR-019) |
| `supabase/functions/_shared/payments/` | Le contrat `PaymentProvider` et son adaptateur Paddle. Le seul code qui nomme un fournisseur de paiement |
| `apps/app/lib/app/` | Thème, routeur, shell responsive, providers |
| `apps/app/lib/app/shell/` | Registre des routes, onglets par rôle, groupes métier, sidebar Web |
| `apps/app/lib/app/theme/` | Tokens : couleurs, espacements, rayons, seuils |
| `apps/app/lib/shared/widgets/` | Design system : 14 composants, [inventaire](apps/app/lib/shared/widgets/README.md) |
| `apps/app/lib/core/auth/` | Supabase Auth, périmètre lu depuis RLS |
| `supabase/tools/` | Scripts qui **écrivent réellement** en base |
| `apps/web/src/content/` | Contenu du site public, typé et versionné. Les pages le lisent, elles ne l'écrivent pas |
| `tools/brand/` | Régénération des rasters de marque |
| `tools/french/` | Reprise des accents : application, messages du serveur, site public. Un seul dictionnaire. Le contrat qui tient dans la durée est le test, pas l'outil |
| `security/pentest/` | Pentest dynamique en Deno contre la stack **locale** seulement (liste blanche codée en dur) : authz, RLS, webhooks, web, abus. CI `pentest.yml`, failles acceptées dans `known.json`, agent `pentesteur` |

## Quatre contrats vérifiés automatiquement

Ces contrôles existent parce qu'une divergence entre deux couches ne se voit pas à la lecture :

* **Permissions** : `supabase/tests/permission-parity.mjs` compare la matrice Dart aux policies, rôle par rôle. Une divergence produit soit un bouton menant à une erreur, soit une fonction inaccessible sans raison.
* **Secrets** : `apps/app/test/core/config/no_server_secrets_test.dart` échoue si une clé serveur entre dans un build client.
* **Site public** : `apps/app/test/core/links/public_site_parity_test.dart` lit `APP_DOC_LINKS` dans `apps/web/src/content/site.ts` et le compare aux chemins que Flutter ouvre. Une route renommée sur le site ne casse rien à la compilation : elle produit une page 404 chez le client, sur l'écran où il cherchait de l'aide.
* **Français** : `apps/app/test/core/i18n/francais_correct_test.dart` échoue si un texte affiché perd son accent ou son apostrophe typographique, ou s'il porte un symbole décoratif (flèche, tiret cadratin, point médian, coche), dans l'application comme sur le site public. Pendant longtemps, aucun des 1348 littéraux de `lib/` n'en portait. Ce n'était pas un défaut d'encodage, mais une habitude d'écriture que rien n'arrêtait. `supabase/tests/unicode-francais.test.mjs` tient l'autre bout : le français traverse la base sans perdre un caractère, et le tri connaît l'alphabet français. **Un message levé par une fonction PostgreSQL s'affiche tel quel chez le client** (`user_message.dart`) : il s'écrit avec ses accents, comme un libellé.

*`sync-contract.mjs` en était un aussi. Il comparait le vocabulaire de la file locale aux types PostgreSQL ; les deux côtés qu'il rapprochait n'existent plus qu'à un seul (ADR-008).*

`npm run test:mutations` injecte douze failles et exige que la suite les détecte, chacune sur un compteur remis à zéro. Une suite qui ne peut pas échouer ne prouve rien : si une mutation passe, réparer les tests avant toute autre chose. En CI, les mutations tournent chaque nuit sur `main` (3 h UTC) et à la demande, pas à chaque PR.

## Vérifier

```bash
cd apps/app        && dart format --output=none --set-exit-if-changed lib test && flutter analyze && flutter test
cd apps/web        && npm run format && npm run lint && npm run typecheck && npm run build
cd supabase/tests  && npm test && npm run test:mutations && npm run test:functions
```

`flutter test` doit précéder les tests base : il exporte les contrats que ceux-ci comparent.

## Après une modification du schéma

```bash
supabase migration new nom_explicite
cd supabase/tests && npm run test:pending   # applique et teste sans rien écrire
supabase db push                            # seulement une fois la preuve faite
```

`npm run test:pending` joue les migrations en attente **dans une transaction annulée**. On ne pousse jamais sans avoir vu la suite passer.

## Dépendances

Flutter : `uuid`, `go_router`, `flutter_riverpod`, `supabase_flutter`, `url_launcher`, `image_picker`, `pdf`, `printing`, `cupertino_icons`, `flutter_localizations`, `intl`, `shared_preferences`, `flutter_svg`, `share_plus`. Dev : `flutter_lints`.

*`pdf` et `printing` emettent les pieces : facture, recu, bon d'entree, bon de sortie. Un document qui ne quitte pas l'ecran ne prouve rien a une banque ni a la DGI ; `printing` couvre Web, Android et iOS avec le meme appel.*

*`share_plus` sort le CSV des écritures par la feuille de partage du téléphone (ADR-051). `printing` ne partage que du PDF ; sur le Web, le CSV se télécharge par `printing`.*

*`flutter_svg` affiche les icônes métier (poule, sac d’aliment, caisse de poussins…) que Material n’a pas. Une seule porte : `WoussonIcon`, qui lit `assets/icons/`. Les originaux sont dans `icones_wousson/`.*

*`url_launcher` etait deja dans l'arbre, tire par `supabase_flutter`. Le declarer n'ajoute aucun code : il rend visible ce dont l'application se sert pour ouvrir le site public.*

*`drift`, `drift_flutter`, `drift_dev` et `build_runner` ont été retirés avec la base locale (ADR-008). Seule reste la génération des catalogues de textes (`flutter gen-l10n`, ADR-022), faite par `flutter pub get`.*

*`flutter_localizations` et `intl` traduisent les widgets Material, les pluriels, les nombres et les dates ; `shared_preferences` garde la langue choisie pour l’écran de connexion, et rien d’autre (ADR-022).*

Toute dépendance supplémentaire se demande avant d'être ajoutée. Les graphiques d'indicateurs sont dessinés sans bibliothèque tierce, pour cette raison.

## Skills d'agent

### Suivi des tickets

Les tickets vivent dans les issues GitHub de `tandian7/Wousson`, via le CLI
`gh`. Voir `docs/agents/issue-tracker.md`.

### Labels de triage

Les cinq rôles canoniques, chaque label portant le nom de son rôle :
`needs-triage`, `needs-info`, `ready-for-agent`, `ready-for-human`, `wontfix`.
Voir `docs/agents/triage-labels.md`.

### Docs de domaine

Contexte unique. Les ADR vivent dans `docs/architecture/`, **pas** dans
`docs/adr/`. Voir `docs/agents/domain.md`.
