# ADR-048 : Le justificatif suit la dépense

**Statut** : acceptée
**Date** : 2026-11-22
**Liée à** : [ADR-012](ADR-012-alertes-calculees-a-la-demande.md), [ADR-016](ADR-016-cloture-mensuelle.md), [ADR-027](ADR-027-le-responsable-distribue-les-gestes.md), [ADR-028](ADR-028-effacer-une-collecte-ou-une-mortalite.md), [ADR-036](ADR-036-l-achat-d-aliment-entre-en-stock.md)

## Contexte

Le justificatif de dépense existe depuis août 2026 : table `attachments`,
bucket privé `justificatifs`, URL signée d’une heure, compteur dans la liste.
Mais ses règles datent d’avant les blocs de gestes, et elles se contredisent :

* Le dépôt du fichier n’est permis qu’au rôle `farm_operator`. Un responsable
  qui porte le bloc Dépenses (ADR-027) enregistre la dépense, mais ne peut pas
  y joindre sa pièce.
* La lecture ne vérifie que l’organisation, jamais la ferme. Un membre limité à
  une ferme ne voit pas les dépenses des autres, mais il peut lister et ouvrir
  leurs pièces.
* La ligne `attachments` peut être supprimée, alors que le fichier ne le peut
  pas. Supprimer la ligne laisse dans le bucket un fichier que plus personne ne
  retrouve. Le nettoyage que fait l’application après un échec d’insertion
  échoue en silence, pour la même raison.
* Ni la suppression ni le dépôt ne tiennent compte de la clôture du mois
  (ADR-016) ou de l’abonnement, et le journal d’audit n’en garde aucune trace.
* Le nombre de pièces par dépense n’a pas de limite, et le bucket accepte
  10 Mo par fichier.

Côté écran, la photo part en pleine résolution : 2 à 5 Mo, sur des réseaux
lents. On ne peut pas l’ouvrir en grand, ni filtrer les dépenses qui n’ont pas
encore leur pièce.

## Décision

### Les droits sont ceux de la dépense

**Le justificatif suit les droits de sa dépense.** Le joindre ou le retirer
demande le bloc Dépenses et l’accès à la ferme de la dépense : ce sont les
conditions qui permettent déjà de l’enregistrer. Le lire demande ce qui permet
de lire la dépense : la lecture des finances et l’accès à sa ferme.

**Le chemin du fichier mène à la ferme par la dépense.** La convention reste
`{organization_id}/expenses/{expense_id}/{uuid}-{nom}`. La ferme n’est pas dans
le chemin, mais la dépense l’est, et c’est elle qui porte la ferme. Les policies
du bucket lisent le troisième segment et le passent à une fonction `app.*` en
`security definer`. Celle-ci retrouve la dépense, vérifie qu’elle appartient
bien à l’organisation du premier segment, puis applique les mêmes contrôles
que la table. Un chemin qui désigne une dépense inexistante, ou une dépense
d’une autre organisation, est refusé. Mettre la ferme dans le chemin serait
une copie de plus, et une copie peut diverger.

**La ligne et son fichier se désignent mutuellement.** Une contrainte vérifie
que `storage_path` commence par l’organisation et la dépense de la ligne. Elle
est posée `not valid` : les lignes existantes suivent déjà la convention, et
une migration ne doit pas échouer en production sur une ligne ancienne.

### Joindre est toujours permis, retirer seulement tant que le mois est ouvert

**Une pièce s’ajoute même sur un mois clôturé.** Elle ne change aucun montant.
Un reçu retrouvé tard doit pouvoir rejoindre sa dépense. L’ajout est inscrit
dans le journal d’audit.

**Le retrait est bloqué une fois le mois clôturé.** Tant que le mois est
ouvert, une pièce se retire, et le journal garde la ligne effacée.

| Condition | Où elle est tenue |
| --- | --- |
| Bloc Dépenses et accès à la ferme de la dépense | policies `insert` et `delete` de `attachments` et du bucket |
| Lecture des finances et accès à la ferme de la dépense | policies `select` de `attachments` et du bucket |
| Le mois de la dépense n’est pas clôturé, pour un retrait | déclencheur `before delete` |
| L’abonnement n’est pas échu | déclencheur `before insert or delete` |
| Cinq pièces au plus par dépense | déclencheur `before insert`, qui verrouille la dépense |
| L’ajout et le retrait sont conservés | `app.record_audit()` sur `insert` et `delete` |
| 3 Mo au plus par fichier | `file_size_limit` du bucket |

### Le fichier part après sa ligne, et ce qui reste se balaie

**Le fichier part après sa ligne, jamais avant.** L’application efface d’abord
la ligne, qui porte les contrôles et l’audit, puis retire le fichier. La policy
de suppression du bucket ne permet de retirer un fichier que si aucune ligne
`attachments` ne le désigne plus. Cette vérification passe par une fonction
`security definer` : un test fait dans la policy subirait la RLS de
l’appelant, et une ligne qu’il ne voit pas passerait pour une ligne absente.

**Ce qui reste se balaie à la prochaine ouverture.** Un fichier reste orphelin
dans deux cas : son retrait a échoué après l’effacement de sa ligne, ou son
dépôt a réussi mais l’insertion de sa ligne a échoué. Dans les deux cas, il
est dans le dossier de sa dépense. Chaque fois que l’application charge ou
modifie les pièces d’une dépense, elle liste ce dossier, le compare aux lignes
et retire les fichiers sans ligne. Elle épargne ceux de moins de dix minutes :
un autre appareil peut être entre le dépôt et l’insertion, et retirer son
fichier ferait naître une ligne qui pointe vers le vide. Le balayage suit la
règle de l’ADR-012 : la pile n’a pas d’ordonnanceur, le travail se fait quand
un membre ouvre l’écran.

### L’application envoie des fichiers légers, quelle que soit la plateforme

**L’image est réduite avant l’envoi.** Appareil photo ou galerie, réduite par
`image_picker` à 1600 px de large et à la qualité 70 : quelques centaines de
Ko au lieu de plusieurs Mo, sans dépendance nouvelle.

**Le poids se contrôle après la réduction, partout.** Sur le Web, la réduction
dépend du navigateur et peut ne pas se faire. L’application ne s’y fie donc
pas. Elle mesure le fichier obtenu, sur toutes les plateformes, et refuse avant
l’envoi tout fichier de plus de 3 Mo, avec un message qui demande une image plus
légère. Le bucket applique la même limite : l’écran prévient, le serveur
décide. Les fichiers déjà déposés ne sont pas touchés.

**L’écran.** Une pièce se joint à la création de la dépense, ou plus tard
depuis sa fiche. Elle s’ouvre en plein écran. La liste des dépenses propose le
filtre « Sans justificatif ».

**Une dépense annulée garde sa pièce.** L’annulation change le statut, elle ne
supprime rien (ADR-036). Une dépense barrée sans son reçu ne s’expliquerait
plus devant un comptable.

## Conséquences

* Le PDF n’est pas proposé : `image_picker` ne le choisit pas, et `file_picker`
  serait une dépendance de plus. Le bucket continue de l’accepter, donc
  l’ajouter plus tard ne touchera que l’écran.
* Remplacer une pièce, c’est retirer l’ancienne puis joindre la nouvelle :
  deux gestes, tous deux visibles dans le journal. Sur un mois clôturé, une
  pièce erronée reste jointe : la bonne s’ajoute à côté.
* Un orphelin dans une dépense que personne ne rouvre reste dans le bucket. Il
  n’est rattaché à rien et seul un membre autorisé sur sa ferme pourrait le
  lister. C’est de la place perdue, pas une fuite.
* Les pièces jointes aux ventes (`sale_id`) ne changent pas, hormis la lecture,
  qui vérifie désormais la ferme de la vente. Leur dépôt fera l’objet d’une
  décision à part, s’il est proposé un jour.

## Vérifications

Tests base :

* Un membre qui a le bloc Dépenses joint et retire une pièce. Un membre sans le
  bloc ne peut faire ni l’un ni l’autre, même s’il a le rôle gestionnaire.
* Un responsable qui a le bloc Dépenses peut déposer le fichier.
* Un membre limité à la ferme A ne lit ni les lignes ni les fichiers des
  dépenses de la ferme B, et ne peut pas y déposer de fichier.
* Un fichier déposé sous une dépense d’une autre organisation, ou sous une
  dépense inexistante, est refusé. Une ligne dont le chemin ne correspond pas à
  sa dépense est refusée.
* La sixième pièce d’une dépense est refusée, avec un message en français.
* Sur un mois clôturé, une pièce se joint mais ne se retire pas.
* Avec un abonnement échu, une pièce ne se joint ni ne se retire.
* L’ajout et la suppression écrivent leur ligne dans `audit_log`.
* Un fichier encore rattaché ne peut pas être retiré du bucket. Il le peut une
  fois sa ligne effacée.
* Annuler une dépense conserve ses pièces.

Côté application :

* Le balayage retire un fichier sans ligne de plus de dix minutes, et épargne
  un fichier plus récent.
* Un fichier de plus de 3 Mo est refusé avant l’envoi.
* Une photo prise sur le téléphone s’ouvre sur un autre appareil.
* Le filtre « Sans justificatif » ne montre que les dépenses sans pièce.
