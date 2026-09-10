# Wousson

SaaS B2B de gestion de fermes avicoles pondeuses. Multi-tenant.

Code de production. Les regles qui gouvernent ce depot sont dans
[CLAUDE.md](CLAUDE.md) et dans [docs/](docs/). Ces documents font autorite.

## Etat d'avancement

**Le produit n'est pas fini.** Le socle l'est : identite, permissions,
isolation multi-tenant, navigation, journal d'audit, agregats par periode. Le
metier, lui, commence a peine.

Les vingt-trois ecrans du registre sont branches : chacun lit la base et
ecrit ce que son role autorise. Ce qui manque n'est plus de l'ecran vide,
c'est du metier -- comparaison de periodes, journal d'activite cote client,
abonnements payants.

### Deux decisions recentes a connaitre avant de lire le code

**L'application ne parle qu'a Supabase.** Le miroir SQLite et la file de
synchronisation ont ete retires -- voir
[ADR-008](docs/architecture/ADR-008-supabase-source-unique.md). Sans reseau,
l'application ne fonctionne pas, et le dit. C'est un recul assume : une
couche offline qui ne redescendait jamais rien n'etait pas de l'offline mais
un cache d'ecriture qui donnait l'illusion de fonctionner.

**La ferme porte le cheptel.** Ni lot, ni batiment -- voir
[ADR-009](docs/architecture/ADR-009-la-ferme-porte-le-cheptel.md). L'eleveur
ne pense pas « le lot PONDEUSE-01 du poulailler 2 » ; il compte ses poules et
ses oeufs a l'echelle de sa ferme. Une ferme est desormais utilisable des sa
creation.

### Ce qui fonctionne vraiment

| Ecran | Role | Ce qu'il fait |
| --- | --- | --- |
| Connexion, mot de passe oublie | tous | Supabase Auth, lien de reinitialisation |
| Cheptel | responsable | mise en place, effectif et age calcules depuis les evenements, historique des mouvements |
| Mortalite | gestionnaire | declare, met a jour l'effectif immediatement, plafonne a l'effectif reel |
| Collecte | gestionnaire | alveoles et unites, casses et sales, taux de ponte immediat, une par ferme et par jour |
| Accueil, Production, Finances | responsable | suivi par jour, semaine, mois, annee sur les quatre dimensions |
| Stocks, Aliment | gestionnaire | entrees, sorties, historique par article avec l'auteur de chaque saisie |
| Ventes, Depenses, Creances, Marges | gestionnaire, responsable | ecritures par devise, encaissements, restes dus |
| Pieces | gestionnaire | facture, recu, bon d'entree, bon de sortie -- numerotes par le serveur, imprimes en PDF |
| Arrivages, Mouvements, Historique | responsable | evenements du cheptel, transferts entre fermes en une seule ecriture |
| Fermes, Parametres | responsable | devise, reglages d'exploitation, securite du compte |
| Utilisateurs | responsable, plateforme | invite, revoque, jeton a usage unique |
| Organisations, Support | plateforme | ouvre un client avec sa ferme et son responsable, saisit son identite legale, lit le journal d'audit |
| Compte | tous | identite, photo, autres fonctionnalites, deconnexion |

### Le suivi par periode

C'est ce que le produit ne savait pas faire : dire la duree. Il disait
l'instant -- effectif du jour, collecte du jour, stock courant -- alors que
c'est la duree qui fait decider.

Quatre mailles (`jour`, `semaine`, `mois`, `annee`) sur quatre dimensions :

| Dimension | Ce qu'on suit |
| --- | --- |
| Production | oeufs, alveoles, casses, sales, jours saisis, taux de ponte |
| Cheptel | effectif de fin, arrivages, mortalites, reformes, taux de mortalite |
| Aliment | consomme, achete, ratio reel par poule et par jour |
| Finances | depenses, ventes, encaissements, marge, creances -- **par devise** |

Plus le **cout de production par alveole**, que `CLAUDE.md` exige accessible
en moins de trois clics : ouvrir l'ecran en fait un.

Tout est calcule par PostgreSQL a la demande, jamais stocke -- meme regle que
l'effectif. Voir [docs/indicateurs.md](docs/indicateurs.md) et
[ADR-010](docs/architecture/ADR-010-suivi-par-periode.md).

### Les pieces que l'exploitation emet

Quatre documents, une seule mise en page, un seul en-tete :

| Piece | Prefixe | Emise quand |
| --- | --- | --- |
| Facture | `FA` | une vente passe en `confirmed` |
| Recu de paiement | `RC` | un encaissement est enregistre |
| Bon d'entree | `BE` | un mouvement de stock entrant est ecrit |
| Bon de sortie | `BS` | un mouvement de stock sortant est ecrit |

**Le numero vient du serveur, jamais du client.** `app.next_document_number`
consomme un compteur par organisation, par nature de piece et par exercice ;
le verrou de ligne serialise deux ventes confirmees au meme instant depuis
deux appareils. Une insertion qui porterait son propre numero est refusee, et
un numero emis ne se modifie plus. L'exercice est l'annee civile : la suite
repart au 1er janvier, ce que l'AUDCIF impose.

Un brouillon n'a pas de numero. Le lui donner garantirait des trous dans la
suite le jour ou il est abandonne -- et une suite trouee se fait rejeter en
bloc.

**Seul le gestionnaire emet une piece.** Le responsable lit les memes
ecritures mais ne les a pas saisies ; lui ouvrir le bouton d'impression
melangerait qui a enregistre la vente et qui en sort la facture. La facture
porte en plus l'etat net de la transaction -- montant deja regle, reste du --
et pas seulement ce qui a ete vendu.

**Rien ne s'imprime sans emetteur identifiable.** Tant que l'organisation n'a
pas sa raison sociale, son NIF, son RCCM et son adresse, l'application refuse
d'emettre et nomme ce qui manque. Ces mentions sont saisies par l'equipe
Wousson dans la console : elles engagent chaque piece deja imprimee, et un NIF
corrige apres coup contredirait tout ce qui est sorti avant.

### Ce qui reste a ecrire

Les comptes marchands. Le rail de paiement existe -- reference, adaptateurs,
webhooks signes, trois fournisseurs interchangeables ([ADR-019](docs/architecture/ADR-019-fournisseurs-de-paiement-interchangeables.md))
-- mais aucun contrat n'est ouvert et aucun secret n'est pose. Orange Money
encaisse des la premiere notification signee ; PayPal et Stripe aussi,
depuis qu'un tarif en euros est publie -- ni l'un ni l'autre ne facture en
francs guineens.

La relance avant echeance : personne n'est prevenu que sa periode finit
dans cinq jours.

La comparaison de periodes -- « ce mois contre le mois dernier » -- et le
journal d'activite cote client, dont la permission `audit.read` existe deja
sans ecran pour elle.

### Aucune donnee metier dans le code

Tout ce que l'application affiche vient de PostgreSQL. Les causes de
mortalite proposees a la saisie -- les dernieres a vivre en dur, dans un
widget -- descendent desormais de la base, par organisation.

Un test E2E le fige : il verifie que la premiere cause proposee est bien
celle que le serveur ordonne.

### Et le site public

Entierement pre-rendu. Quatre entrees de barre : Fonctionnalites, Tarifs,
Ressources, A propos. Le guide et le centre d'aide se rejoignent sous
« Ressources », parce qu'ils repondent a deux questions differentes et qu'il
vaut mieux le dire que les melanger.

Les fonctionnalites se lisent par domaine metier -- cheptel, production,
aliment et stocks, depenses et ventes, creances, indicateurs -- chacun avec
sa page et les regles que le serveur applique reellement.

Le texte vit dans `apps/web/src/content/`, type et versionne. Les pages le
lisent, elles ne l'ecrivent pas. C'est aussi ce que l'application Flutter
ouvre plutot que d'en porter une seconde copie : voir
[apps/web/README.md](apps/web/README.md).

La page Tarification dit comment l'abonnement est construit et ce qu'il
comprend, mais n'affiche aucun montant : la table `plans` ne contient pas
encore d'offre publiee, et une grille inventee ne servirait personne.

## Structure

```
apps/app/            Application Flutter : Web, Android, iOS, une seule base de code
apps/web/            Site public Next.js : SEO, marketing, documentation
supabase/migrations/ Schema PostgreSQL et politiques RLS
supabase/tests/      Tests d'isolation, en transaction toujours annulee
supabase/tools/      Scripts qui ecrivent reellement en base
tools/brand/         Regeneration des rasters de marque depuis les SVG
docs/                Architecture, roles, base de donnees, indicateurs, finance, design
docs/architecture/   Decisions structurantes (ADR)
wousson-logo/        Identite visuelle et ses regles de construction
.github/workflows/   Integration continue, filtree par chemin
```

Le raisonnement derriere cette structure : [docs/architecture/ADR-001-monorepo.md](docs/architecture/ADR-001-monorepo.md).

## Prerequis

| Outil | Version | Necessaire pour |
| --- | --- | --- |
| Flutter | 3.41 ou plus (Dart 3.11) | `apps/app` |
| Node.js | 20 ou plus | `apps/web` |
| Supabase CLI | 2.x | `supabase/` |
| Docker | recent | `supabase start`, pile locale complete |

Chaque poste n'installe que la chaine dont il a besoin. La CI installe les deux.

## Configuration

Trois environnements d'execution, trois fichiers, des regles differentes :

```bash
cp apps/app/.env.example            apps/app/.env          # public uniquement
cp apps/web/.env.example            apps/web/.env.local    # public uniquement
cp supabase/functions/.env.example  supabase/functions/.env  # secrets serveur
```

Les trois fichiers produits sont ignores par Git. Seuls les `.env.example`,
remplis de valeurs factices, sont versionnes.

Tout ce qui entre dans un client est lisible par n'importe quel utilisateur :
un APK se decompile, un bundle Web se lit dans le navigateur. La
`service_role key` Supabase, les cles Stripe et les secrets mobile money
vivent uniquement dans les Edge Functions.

Regles completes : [docs/security/environment-variables.md](docs/security/environment-variables.md).

## Backend local

Le backend local porte les migrations et les politiques RLS. C'est la
reference pour developper.

```bash
supabase start          # PostgreSQL, Auth, Storage, Studio
supabase db reset       # rejoue toutes les migrations, puis seed.sql
supabase stop
```

`supabase start` affiche l'URL de l'API et la cle `anon` a reporter dans les
fichiers `.env`. La cle `service_role` affichee dans la meme sortie ne sort
jamais du poste.

Studio : http://localhost:54323
Courriels de test, dont les invitations : http://localhost:54324

Creer une migration :

```bash
supabase migration new nom_explicite
```

Une migration deja appliquee en production ne se modifie pas. On en cree une
nouvelle. Voir [docs/database.md](docs/database.md).

## Lancer l'application

### En trois commandes

```bash
cd apps/app
flutter pub get
flutter run -d chrome --dart-define-from-file=.env
```

Le `--dart-define-from-file=.env` n'est pas optionnel. Sans lui,
l'application demarre sans URL Supabase et s'arrete sur un ecran de
configuration : `AppConfig` refuse de tourner sur une configuration
incomplete plutot que d'echouer plus tard, au premier appel reseau.

### Choisir l'appareil

```bash
flutter devices                                        # ce qui est branche

flutter run -d chrome  --dart-define-from-file=.env    # navigateur
flutter run -d windows --dart-define-from-file=.env    # bureau
flutter run -d <id>    --dart-define-from-file=.env    # telephone ou emulateur
flutter run -d ios     --dart-define-from-file=.env    # macOS uniquement
```

Une seule base de code pour les trois plateformes. Il n'existe ni branche ni
dossier `web`, `android` ou `ios` cote metier.

### Voir les trois mises en page

La disposition suit la LARGEUR, jamais la plateforme. Un navigateur qu'on
redimensionne montre les trois sans rien relancer :

| Largeur | Navigation |
| --- | --- |
| moins de 900 px | barre basse, comme sur telephone |
| 900 a 1199 px | rail lateral compact |
| 1200 px et plus | sidebar groupee par domaine |

### Se connecter

Le jeu de demonstration se pose en une commande, et se retire de meme :

Le mot de passe se fournit par l'environnement et n'est ecrit nulle part
dans le depot :

```bash
WOUSSON_DEMO_PASSWORD="<un mot de passe a vous>" \
  node supabase/tools/seed-demo.mjs   # idempotent, relancable

node supabase/tools/drop-demo.mjs     # suppression complete
```

| Compte | Role | Ce qu'il ouvre |
| --- | --- | --- |
| `fatoumata.camara@demo.invalid` | gestionnaire | Collecte, stocks, ventes, depenses, sur une ferme de ~730 poules |
| `ibrahima.bah@demo.invalid` | gestionnaire | la meme ferme : deux gestionnaires qui ne se confondent pas |
| `mariama.diallo@demo.invalid` | responsable | Accueil, cheptel, finances, utilisateurs |
| `ousmane.sow@demo.invalid` | **admin Wousson** | Clients, paiement, support |

Le jeu couvre **une annee complete** : 365 collectes suivant une vraie courbe
de ponte, douze mois de depenses, cinquante-deux semaines de ventes dont
certaines partiellement reglees. Sans cette profondeur, les mailles mois et
annee s'ouvriraient sur des periodes vides et on ne saurait pas si c'est le
calcul ou les donnees qui manquent.

Les chiffres sont deterministes : deux semis produisent exactement le meme
jeu, sans quoi un test qui verifie « la production de juillet vaut X »
echouerait un jour sur deux sans que rien n'ait change.

L'admin Wousson n'appartient a AUCUNE organisation : c'est le niveau
d'administration au-dessus des clients, et l'ADR-004 lui interdit tout acces
a leurs donnees metier.

> **Ce jeu n'est pas un compte de production.** Les adresses sont en
> `.invalid`, un domaine reserve par la RFC 2606 : rien n'y est routable,
> aucun courriel ne peut y arriver, meme declenche par erreur.
>
> Le depot a publie un temps un mot de passe partage par ces comptes, et
> ces comptes existaient en production. Un audit l'a releve. **Les mots de
> passe correspondants sont a considerer comme compromis** : ils doivent
> etre changes, et le mot de passe de demonstration ne doit plus jamais
> etre ecrit dans un fichier commite.

Pour repartir d'une base entierement vide :

```bash
node supabase/tools/reset-database.mjs            # montre ce qu il ferait
node supabase/tools/reset-database.mjs --confirm  # supprime TOUT, definitivement
node supabase/tools/seed-demo.mjs
```

### Ce qu'il faut regarder en premier

1. `mariama.diallo@demo.invalid` -- l'onglet **Accueil**. Basculer entre Jour,
   Semaine, Mois et Annee : les chiffres et l'histogramme suivent. Le cout
   par alveole est en tete, comme `CLAUDE.md` l'exige.
2. `fatoumata.camara@demo.invalid` -- l'onglet **Collecte**. La collecte du jour
   est deja enregistree : l'ecran le dit au lieu de laisser compter pour
   rien. Le taux de ponte s'affiche pendant la saisie.
3. Couper le reseau et recharger. Les ecrans annoncent l'echec avec un bouton
   de reprise ; aucun n'affiche un vide qui ressemblerait a « rien a voir
   ici ». C'est la contrepartie de l'ADR-008, et elle se verifie a l'oeil.

### Verifications

Dans l'ordre ou la CI les execute :

```bash
dart format --output=none --set-exit-if-changed lib test
flutter analyze --fatal-infos
flutter test --dart-define-from-file=.env
flutter build web --release --dart-define-from-file=.env
```

Aucune etape de generation de code : `build_runner` a ete retire avec Drift.

### Livrer un APK

```bash
flutter build apk --release --dart-define-from-file=.env
# build/app/outputs/flutter-apk/app-release.apk
```

Le fichier `.env` est lu a la COMPILATION : ses valeurs sont figees dans le
binaire. Un APK compile sur une configuration de developpement pointera vers
elle, ou qu'il soit installe.

### Si quelque chose resiste

| Symptome | Cause |
| --- | --- |
| Ecran de configuration au demarrage | `--dart-define-from-file=.env` oublie |
| « Aucun acces » apres connexion | le compte existe mais n'est rattache a aucune organisation active |
| « Perimetre indisponible » | le serveur n'a pas repondu : verifier le reseau, puis reessayer |
| « Aucune ferme » | le compte n'est rattache a aucune ferme -- c'est bien ce que le message dit, et non une erreur deguisee |
| Ecrans vides sur Cheptel ou Collecte | jeu de demonstration absent : `node supabase/tools/seed-demo.mjs` |
| Periodes vides dans Accueil | normal si le jeu vient d'etre seme sur une autre date : le jeu se cale sur le 2026-08-28 |

## Site public

**En construction.** Une seule page, qui annonce le produit. Les tarifs, la
documentation et le blog viendront quand il y aura un produit a vendre.

```bash
cd apps/web
npm install
npm run dev             # http://localhost:3000
```

Verifications :

```bash
npm run format
npm run lint
npm run typecheck
npm run build
```

## Edge Functions

```bash
supabase functions serve --env-file supabase/functions/.env
```

C'est le seul endroit du depot ou des secrets serveur sont attendus. Ils se
deploient par `supabase secrets set --env-file supabase/functions/.env` et ne
transitent jamais par Git.

## Tests de la base de donnees

```bash
cd apps/app        && flutter test      # exporte les contrats
cd supabase/tests  && npm ci && npm test
```

L'ordre compte : `flutter test` ecrit la matrice des permissions que la suite
SQL compare aux policies, role par role.

Ces tests s'executent dans une transaction **toujours annulee**. Ils
peuvent donc tourner contre la base reelle sans y laisser une ligne.

```bash
npm run test:pending    # applique les migrations non poussees, puis annule
npm run test:mutations  # injecte sept failles et exige leur detection
```

Le controle de mutation remet son compteur a zero avant chaque faille. Sans
cela, la faille numero deux heriterait des echecs de la numero un et
passerait pour detectee sans l'etre -- le controleur cesserait de controler,
en silence.

Details : [supabase/tests/README.md](supabase/tests/README.md).

## Integration continue

Trois workflows, filtres par chemin : une modification du site public ne
relance pas la suite Flutter.

| Workflow | Se declenche sur | Verifie |
| --- | --- | --- |
| [app.yml](.github/workflows/app.yml) | `apps/app/**` | format, analyse, tests, builds Web et Android |
| [web.yml](.github/workflows/web.yml) | `apps/web/**` | prettier, eslint, types, build |
| [database.yml](.github/workflows/database.yml) | `supabase/**`, permissions | isolation RLS, parite des contrats, mutations |

Secrets a poser dans *Settings, Secrets and variables, Actions* :
`SUPABASE_URL`, `SUPABASE_ANON_KEY`, `SUPABASE_DB_PASSWORD`.
Jamais la cle `service_role`.

## Design system

Treize composants dans [apps/app/lib/shared/widgets/](apps/app/lib/shared/widgets/) :
boutons, champ, champ de date, champ d'unite, compteur, carte, badge, barre
de progression, notification, loader, etat vide, etat d'erreur, lien vers le
site public. La marque vit dans `brand/`.

Le compteur merite un mot : cibles de 56 px, bien au-dela des 44 px
minimum. `docs/roles-access.md` demande pour les ecrans de saisie « aucun clavier
obligatoire quand c'est evitable », et la raison est concrete -- on saisit
debout dans un poulailler, parfois sous la pluie.

Un ecran choisit un composant et un etat, il ne restyle jamais. Toute
valeur visuelle vient de `app/theme/` : si un token manque, on l'ajoute.

[Inventaire et regles](apps/app/lib/shared/widgets/README.md).

## Regles non negociables

* Une seule base de code Flutter pour Web, Android et iOS. Jamais de branche
  `web`, `android` ou `ios`.
* Aucun secret dans un client. La cle `service_role` Supabase reste cote
  serveur, sans exception. Un test de la CI le verifie a chaque build.
* RLS active sur toute table exposee. Le frontend masque, PostgreSQL protege.
* Aucune valeur calculee stockee comme source de verite. Les evenements font foi.
* Aucune valeur visuelle en dur hors du design system.
* Une migration appliquee en production ne se modifie pas.

## Documentation

| Fichier | Contenu |
| --- | --- |
| [docs/architecture.md](docs/architecture.md) | Vue d'ensemble, stack, structure Flutter, responsive |
| [docs/roles-access.md](docs/roles-access.md) | Les 4 roles, matrice d'acces, scope, permissions |
| [docs/database.md](docs/database.md) | Multi-tenant, RLS, audit, evenements, performance |
| [docs/indicateurs.md](docs/indicateurs.md) | Suivi par periode : jour, semaine, mois, annee |
| [docs/offline-sync.md](docs/offline-sync.md) | **Historique.** Ce qui existait avant l'ADR-008 |
| [docs/finance-billing.md](docs/finance-billing.md) | Finances, abonnements, paiements, storage |
| [docs/design-system.md](docs/design-system.md) | Tokens, composants, palette, typographie |
| [docs/workflow.md](docs/workflow.md) | Git, CI/CD, versions, feature flags, tests, observabilite |
| [docs/security/environment-variables.md](docs/security/environment-variables.md) | Variables publiques, secrets, `.env`, secrets CI |
| [docs/architecture/](docs/architecture/) | Decisions d'architecture (ADR) |

Douze decisions structurantes, chacune ecrite AVANT son implementation :

| ADR | Ce qu'elle fixe |
| --- | --- |
| [001](docs/architecture/ADR-001-monorepo.md) | Monorepo unique |
| [002](docs/architecture/ADR-002-multi-tenancy-rls.md) | Isolation par RLS, `organization_id` partout |
| [003](docs/architecture/ADR-003-evenements-source-de-verite.md) | Aucun agregat stocke, l'effectif se reconstruit |
| [004](docs/architecture/ADR-004-acces-support-plateforme.md) | La plateforme n'a aucun acces RLS aux donnees metier |
| [005](docs/architecture/ADR-005-navigation-par-role.md) | Navigation composee par role, pas filtree |
| ~~[006](docs/architecture/ADR-006-modele-de-lecture-local.md)~~ | *Remplacee par 008.* Miroir SQLite pour l'agent terrain |
| [007](docs/architecture/ADR-007-navigation-web-groupee.md) | Deux presentations, un seul registre |
| [008](docs/architecture/ADR-008-supabase-source-unique.md) | Supabase est la seule source de donnees |
| [009](docs/architecture/ADR-009-la-ferme-porte-le-cheptel.md) | La ferme porte le cheptel : ni lot, ni batiment |
| [010](docs/architecture/ADR-010-suivi-par-periode.md) | Suivi par periode, agregats calcules et jamais stockes |
| ~~[011](docs/architecture/ADR-011-le-responsable-saisit-la-collecte.md)~~ | *Abandonnee.* La collecte n'est pas partagee avec le responsable |
| [012](docs/architecture/ADR-012-alertes-calculees-a-la-demande.md) | Alertes produites par le client, pour lui seul. Un seul canal : l'application |

Une ADR remplacee n'est pas supprimee : son raisonnement reste le meilleur
point de depart le jour ou la question se rouvre.

## La suite

Dans l'ordre ou ces chantiers se tiennent :

1. **Justificatif photographie** sur une depense et sur une vente. Le
   bucket, ses policies et `FinanceRepository.attachToExpense` existent
   deja ; aucun ecran ne les appelle encore. C'est le seul endroit du depot
   ou une methode attend son ecran. Les pieces emises couvrent desormais ce
   que l'exploitation *produit* ; il reste a ranger ce qu'elle *recoit*.
2. **Journal d'activite cote client** -- « qui a saisi quoi, quand, depuis
   quel appareil ». La permission `audit.read` est accordee au responsable
   et n'a aucun ecran.
3. **Comparaison de periodes** -- « ce mois contre le mois dernier ». Le
   calcul est trivial, la presentation ne l'est pas.
4. **Abonnements** -- plans, paiements, essais. Rien n'est branche.

**L'offline reviendra probablement**, et ce sera un ADR a part entiere. Il
devra traiter ce que l'ADR-006 decrivait sans que ce soit ecrit : le tirage
descendant, la resolution de conflits et la reprise apres reinstallation. On
ne le rebatit pas tant que le produit connecte n'est pas juste.

Deux points de securite restent dus. Les deux se reglent dans un tableau de
bord, pas dans le depot : la marche a suivre est dans
[docs/deploiement.md](docs/deploiement.md).

* **Revoquer la cle `service_role`.** Elle a ete exposee pendant le
  developpement et doit etre consideree comme compromise. *Elle ne se fait
  plus tourner* : Supabase a retire cette possibilite pour les cles
  heritees, et regenerer le secret JWT invaliderait aussi la cle `anon`,
  donc l'application. La revocation passe par la migration vers les
  nouvelles cles -- publiable et secrete -- qui se remplacent
  independamment. Le code accepte deja les deux formes, la nouvelle
  l'emportant des qu'elle est posee ; c'est la **desactivation** des cles
  heritees qui revoque. Elles disparaissent de toute facon fin 2026.
* **SMTP personnalise.** Le SMTP par defaut de Supabase plafonne a environ
  deux courriels par heure. Les invitations et les reinitialisations de mot
  de passe en dependent. L'expediteur vise est `noreply@wousson.com`, ce qui
  suppose `wousson.com` authentifie chez Brevo -- SPF, DKIM et DMARC dans la
  zone Cloudflare.

## Licence

Voir [LICENSE](LICENSE).
