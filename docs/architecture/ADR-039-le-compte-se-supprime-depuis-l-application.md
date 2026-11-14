# ADR-039 : Le compte se supprime depuis l’application

**Statut** : acceptée
**Date** : 2026-11-13
**Complète** : [ADR-026](ADR-026-ce-que-voit-l-equipe-wousson.md)
**Liée à** : [ADR-014](ADR-014-reinitialisation-sans-session.md), [ADR-017](ADR-017-changement-d-adresse-sans-session.md), [ADR-023](ADR-023-inscription-en-libre-service.md)

## Contexte

Apple et Google refusent une application où l’on crée un compte sans
pouvoir le supprimer depuis l’application elle-même. L’ADR-023 a ouvert
l’inscription en libre-service ; la condition s’applique donc.

L’ADR-026 décrit la suppression d’une organisation, demandée par le
responsable. Deux choses lui manquent pour répondre à cette exigence :

1. `delete_organization` efface l’organisation et **laisse les comptes**.
   Le responsable qui a tout fait supprimer peut encore se connecter.
2. **Le gestionnaire n’a aucun geste.** Seul le responsable demande, et sa
   demande porte sur toute l’organisation.

Une contrainte pèse sur le second point. Chaque saisie porte son auteur
(`created_by`), et `profiles` a été posé pour que « collecte créée par
Mamadou » reste lisible après le départ de Mamadou. Effacer la ligne du
compte casserait ces références, ou obligerait à les vider : la ferme ne
saurait plus qui a compté quoi.

## Décision

### L’organisation supprimée emporte ses comptes

Quand `delete_organization` exécute une suppression **demandée**, délai
échu, elle efface aussi les comptes des membres. Il ne reste alors aucune
saisie à attribuer : rien ne retient plus ces comptes.

Deux exceptions, tenues par la fonction :

* un compte de l’équipe Wousson n’est jamais effacé par ce chemin ;
* un compte encore membre d’une autre organisation ne l’est pas non plus.

**La coquille vide garde ses comptes.** L’ADR-026 laisse l’équipe effacer
sans demande une organisation qui n’a rien saisi. Personne n’a demandé la
suppression de ces comptes-là : ils restent, et leur titulaire peut créer
une autre organisation.

### Un membre ferme son propre compte

Depuis Paramètres, Sécurité, avec son mot de passe. Le geste est immédiat
et ne se défait pas.

| | |
| --- | --- |
| L’appartenance à l’organisation | retirée |
| L’adresse, le mot de passe, les sessions | détruits : plus aucune connexion |
| Le téléphone, la photo | effacés |
| **Le nom** | **gardé**, sur les saisies déjà faites |
| Les saisies | inchangées, toujours attribuées |

**Le nom reste, et l’écran le dit avant le geste.** Une saisie sans
auteur ne vaut plus rien pour celui qui tient les comptes de la ferme, et
ces écritures appartiennent à l’organisation, pas à celui qui les a
tapées.

**Le dernier responsable actif ne ferme pas son compte.** Il laisserait
une organisation que personne ne peut plus administrer. Il demande la
suppression de l’organisation (ADR-026), ou nomme d’abord un autre
responsable.

**L’équipe Wousson n’a pas ce geste.** Ses comptes se gèrent hors de
l’application.

### Comment

Le mot de passe se vérifie côté serveur, dans une fonction Edge
`delete-account`, pour la raison de l’ADR-017 : le vérifier depuis
l’application remplacerait la session de l’appareil.

1. La fonction appelle `close_account`, ouverte à `service_role` seul.
   Elle refuse le dernier responsable, retire l’appartenance, vide le
   profil sauf le nom, et écrit `audit_log`. Une seule transaction.
2. Puis elle demande à GoTrue une suppression **douce** du compte :
   l’adresse et le mot de passe sont détruits, les sessions fermées, et la
   ligne reste pour que les références des saisies tiennent.

**Les deux étapes ne partagent pas de transaction**, GoTrue n’y participe
pas. Si la seconde échoue, le compte existe encore sans organisation : la
fonction répond par une erreur, et un second essai reprend là où le
premier s’est arrêté. `close_account` ne fait rien la seconde fois.

L’application se déconnecte ensuite.

## Ce que cette décision ne fait pas

**Elle ne rend pas l’adresse réutilisable avec son historique.** Quelqu’un
qui se réinscrit avec la même adresse ouvre un compte neuf.

**Elle n’offre aucun délai au membre.** Les trente jours de l’ADR-026
protègent une comptabilité ; ici rien de la ferme n’est perdu, et le
responsable peut réinviter la personne.

**Elle ne donne pas le geste à un compte sans organisation**, celui d’une
inscription jamais terminée. Il n’atteint pas l’écran Paramètres. Ce
compte se supprime sur demande au support, en attendant un écran.

## Conséquences

* `delete_organization` change de promesse : son commentaire d’origine
  disait « les comptes survivent ». Ce n’est plus vrai pour une
  suppression demandée.
* Une permission, `profile.delete`, aux deux rôles clients.
* Une fonction Edge de plus à déployer, après la migration.
* La console de l’équipe n’affiche pas la date de la demande. Le refus
  de `delete_organization` la donne : « suppression possible à partir
  du… ». Un affichage reste à faire.
