# Labels de triage

Les skills raisonnent sur cinq rôles canoniques. Ce fichier associe chaque rôle
à la chaîne de label réellement employée dans le suivi de ce dépôt.

| Rôle dans les skills | Label dans notre suivi | Ce qu'il veut dire                        |
| -------------------- | ---------------------- | ----------------------------------------- |
| `needs-triage`       | `needs-triage`         | À évaluer par un mainteneur               |
| `needs-info`         | `needs-info`           | En attente d'une précision du rapporteur  |
| `ready-for-agent`    | `ready-for-agent`      | Entièrement spécifié, un agent peut le prendre |
| `ready-for-human`    | `ready-for-human`      | Demande une implémentation humaine        |
| `wontfix`            | `wontfix`              | Ne sera pas traité                        |

Quand un skill nomme un rôle (« poser le label prêt-pour-agent »), employer la
chaîne de la colonne de droite.

**Quatre de ces labels manquent sur `lansanacisse/Wousson`.** Seul `wontfix`
existe, hérité du jeu par défaut de GitHub.

Et `/triage` **pose** les labels, il ne les crée jamais. Tant que les quatre
manquants n'ont pas été créés une fois, il échouera sur « label not found » :

```bash
gh label create needs-triage    --description "A evaluer par un mainteneur"
gh label create needs-info      --description "En attente d une precision du rapporteur"
gh label create ready-for-agent --description "Entierement specifie, un agent peut le prendre"
gh label create ready-for-human --description "Demande une implementation humaine"
```

Pour changer de vocabulaire, modifier la colonne de droite — `triage` posera
alors les labels existants au lieu d'en créer des doublons.
