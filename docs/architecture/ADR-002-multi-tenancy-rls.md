# ADR-002 : Multi-tenancy par colonne et isolation par RLS

* Statut : accepte
* Date : 2026-08-26
* Portee : schema PostgreSQL, securite, toutes les features

## Contexte

Wousson heberge plusieurs organisations clientes dans une seule base. Une
fuite de donnees entre deux organisations est l'incident le plus grave que
le produit puisse subir : il est irreversible, il se raconte, et il tue un
SaaS B2B.

`docs/database.md` fixe l'exigence : aucune donnee d'une organisation n'est
accessible a une autre, quel que soit le chemin d'appel. L'application
Flutter parle directement a PostgREST : il n'existe aucune couche serveur
intermediaire ou placer un filtre. La base est donc le seul endroit ou
l'isolation peut etre garantie.

## Decision

### 1. Une colonne, pas un schema par client

Toutes les tables metier vivent dans le schema `public` et portent
`organization_id uuid not null references organizations(id)`.

`organization_id` est present **meme lorsqu'il est deduisible** par jointure.
Une collecte d'oeufs appartient a un lot, qui appartient a une ferme, qui
appartient a une organisation : la colonne est malgre tout portee par la
collecte.

C'est une denormalisation assumee. Elle achete trois choses :

* Chaque politique RLS se lit sur une seule colonne de la ligne courante,
  sans jointure. Une politique sans jointure est une politique qu'on peut
  relire et croire.
* Un index sur `(organization_id, ...)` sert a la fois le filtrage RLS et
  les requetes applicatives.
* La coherence est verifiee par contrainte, pas par convention : chaque
  table enfant porte une cle etrangere composite vers le parent, incluant
  `organization_id`. Il devient **impossible** d'ecrire une collecte dont
  l'organisation differerait de celle de son lot. Le SGBD refuse.

Ce dernier point est l'argument decisif. Sans lui, une erreur applicative
pourrait creer une ligne orpheline visible par la mauvaise organisation.

### 2. L'appartenance se lit par fonction SECURITY DEFINER

Une politique sur `organization_members` qui interrogerait
`organization_members` provoquerait une recursion infinie. C'est le piege
classique de RLS sur Supabase.

L'appartenance est donc lue par des fonctions `security definer` placees
dans un schema `app` non expose a l'API :

```
app.current_user_org_ids()      organisations ou l'utilisateur est actif
app.is_org_member(uuid)         appartenance active a une organisation
app.has_org_role(uuid, ...)     appartenance avec un role parmi une liste
app.current_user_farm_ids()     fermes accessibles, pour le scope ferme
app.is_platform_admin()         appartenance a l'equipe Wousson
```

Ces fonctions sont `stable`, ce qui permet a PostgreSQL de les evaluer une
fois par requete et non une fois par ligne. Elles fixent
`search_path = ''` : sans cela, un utilisateur pouvant creer des objets
pourrait detourner la resolution de noms a l'interieur d'une fonction qui
s'execute avec les droits du proprietaire.

### 3. Le statut compte autant que l'appartenance

`app.current_user_org_ids()` ne retourne que les organisations ou le membre
est `active`. Un membre `invited`, `suspended` ou `disabled` n'obtient
aucune ligne, sur aucune table.

C'est ce qui rend la suspension d'un compte reellement effective, y compris
pour un appareil deja authentifie dont le jeton est encore valide.

### 4. platform_admin n'est pas un role d'organisation

`docs/roles-access.md` separe la plateforme du client. Cette separation est
rendue structurelle :

* Le type `org_role` ne contient que `farm_manager`, `farm_operator` et
  `field_agent`. `platform_admin` n'en fait pas partie. Un client ne peut
  pas se voir attribuer ce role, meme par erreur de code : la valeur
  n'existe pas dans le type.
* L'appartenance a l'equipe Wousson vit dans une table `platform_admins`
  distincte, sur laquelle aucun utilisateur authentifie n'a de droit
  d'ecriture. Seul le `service_role` y touche.

### 5. RLS est activee avant que les policies existent

Chaque table est creee avec `enable row level security` des sa migration de
creation, sans aucune policy.

En PostgreSQL, RLS activee sans policy refuse tout. Une table nouvellement
creee est donc fermee par defaut, puis ouverte explicitement. L'ordre
inverse laisserait une fenetre pendant laquelle la table serait lisible par
n'importe quel utilisateur authentifie.

`force row level security` est ajoutee pour que le proprietaire de la table
soit lui aussi soumis aux politiques.

## Consequences

Positif :

* L'isolation est garantie par le SGBD, pas par du code applicatif. Un
  appel direct a l'API avec un jeton valide ne contourne rien.
* Un oubli de `where organization_id = ...` cote client n'a aucune
  consequence de securite.
* La cle etrangere composite rend l'incoherence inter-organisation
  impossible, pas seulement improbable.
* Une table nouvelle est fermee tant que personne ne l'a explicitement
  ouverte.

Negatif, et ce qu'on en fait :

* Toute requete porte un filtre RLS implicite. Chaque table recoit donc un
  index dont `organization_id` est la premiere colonne. Ce n'est pas
  optionnel.
* Les fonctions `security definer` sont du code privilegie. Elles sont peu
  nombreuses, courtes, sans parametre libre, et concentrees dans une seule
  migration relue avec attention.
* La colonne redondante alourdit legerement les ecritures. Le cout est
  negligeable devant la garantie obtenue.

## Alternatives ecartees

**Un schema PostgreSQL par organisation.** Isolation plus forte sur le
papier, mais chaque migration devrait etre rejouee sur des milliers de
schemas, et PostgREST devrait router dynamiquement. Ingerable a l'echelle
visee par `docs/architecture.md`.

**Une base par organisation.** Meme probleme, multiplie. Reserve aux
contrats entreprise avec exigence de residence des donnees, si un tel
besoin apparait un jour.

**Filtrer dans l'application.** Exclu par `CLAUDE.md` : le frontend n'est
jamais une couche de securite. Un appel direct a PostgREST contournerait
tout filtre applicatif.

**Lire l'appartenance depuis les claims du JWT.** Evite une jointure, mais
un jeton reste valide jusqu'a son expiration : un membre suspendu
conserverait son acces pendant une heure. Inacceptable pour une revocation.
