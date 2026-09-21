# Suivi des tickets : GitHub

Les tickets et les specs de ce dépôt vivent dans les issues GitHub de
`lansanacisse/Wousson`. Toutes les opérations passent par le CLI `gh`.

## Conventions

- **Créer** : `gh issue create --title "..." --body "..."`. Pour un corps sur
  plusieurs lignes, utiliser un heredoc.
- **Lire** : `gh issue view <numéro> --comments`, en récupérant aussi les labels.
- **Lister** : `gh issue list --state open --json number,title,body,labels,comments --jq '[.[] | {number, title, body, labels: [.labels[].name], comments: [.comments[].body]}]'`, avec les filtres `--label` et `--state` voulus.
- **Commenter** : `gh issue comment <numéro> --body "..."`
- **Poser ou retirer un label** : `gh issue edit <numéro> --add-label "..."` / `--remove-label "..."`
- **Fermer** : `gh issue close <numéro> --comment "..."`

Le dépôt se déduit de `git remote -v` ; `gh` le fait tout seul depuis un clone.

## Les pull requests comme surface de demande

**PR comme surface de demande : non.** _(Passer à `oui` si ce dépôt traite les
PR externes comme des demandes de fonctionnalité ; `/triage` lit ce drapeau.)_

À `oui`, les PR suivent les mêmes labels et les mêmes états que les issues,
avec les équivalents `gh pr` :

- **Lire une PR** : `gh pr view <numéro> --comments`, et `gh pr diff <numéro>` pour le diff.
- **Lister les PR externes à trier** : `gh pr list --state open --json number,title,body,labels,author,authorAssociation,comments`, puis ne garder que les `authorAssociation` valant `CONTRIBUTOR`, `FIRST_TIME_CONTRIBUTOR` ou `NONE` (écarter `OWNER`, `MEMBER`, `COLLABORATOR`).
- **Commenter, étiqueter, fermer** : `gh pr comment`, `gh pr edit --add-label`/`--remove-label`, `gh pr close`.

GitHub partage un seul espace de numéros entre issues et PR : un `#42` nu peut
être l'un ou l'autre. Résoudre avec `gh pr view 42`, et retomber sur
`gh issue view 42`.

## Quand un skill dit « publier dans le suivi des tickets »

Créer une issue GitHub.

## Quand un skill dit « récupérer le ticket concerné »

Lancer `gh issue view <numéro> --comments`.

## Opérations de cartographie

Utilisées par `/wayfinder`. La **carte** est une issue unique, et ses tickets
sont des issues **enfants**.

- **Carte** : une issue portant le label `wayfinder:map`, dont le corps tient les sections Notes / Décisions prises / Brouillard. `gh issue create --label wayfinder:map`.
- **Ticket enfant** : une issue rattachée à la carte comme sous-issue GitHub (`gh api` sur le point d'entrée des sous-issues). Là où les sous-issues ne sont pas activées, ajouter l'enfant à une liste de tâches dans le corps de la carte et poser `Part of #<carte>` en tête du corps de l'enfant. Labels : `wayfinder:<type>` (`research`, `prototype`, `grilling`, `task`). Une fois pris, le ticket est assigné à celui qui le mène.
- **Blocage** : les **dépendances natives** de GitHub, la représentation canonique et visible dans l'interface. Ajouter une arête avec `gh api --method POST repos/<owner>/<repo>/issues/<enfant>/dependencies/blocked_by -F issue_id=<id-base-du-bloqueur>`, où `<id-base-du-bloqueur>` est l'**identifiant numérique de base** du bloqueur (`gh api repos/<owner>/<repo>/issues/<n> --jq .id`, _pas_ le `#numéro` ni le `node_id`). GitHub renvoie `issue_dependencies_summary.blocked_by` (bloqueurs ouverts seulement, c'est la barrière vivante). Là où les dépendances ne sont pas disponibles, retomber sur une ligne `Blocked by: #<n>, #<n>` en tête du corps de l'enfant. Un ticket est débloqué quand tous ses bloqueurs sont fermés.
- **Interroger la frontière** : lister les enfants ouverts de la carte (`gh issue list --state open`, limité aux sous-issues ou à la liste de tâches de la carte), écarter ceux qui ont un bloqueur ouvert (`issue_dependencies_summary.blocked_by > 0`, ou une issue ouverte dans la ligne `Blocked by`) ou un assigné ; le premier dans l'ordre de la carte l'emporte.
- **Prendre** : `gh issue edit <n> --add-assignee @me`, première écriture de la séance.
- **Résoudre** : `gh issue comment <n> --body "<réponse>"`, puis `gh issue close <n>`, puis ajouter un pointeur de contexte (gist et lien) aux Décisions prises de la carte.
