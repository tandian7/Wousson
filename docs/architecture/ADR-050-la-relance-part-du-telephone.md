# ADR-050 : La relance part du téléphone

**Statut** : acceptée
**Date** : 2026-12-06
**Liée à** : [ADR-012](ADR-012-alertes-calculees-a-la-demande.md), [ADR-022](ADR-022-deux-langues-francais-et-anglais.md), [ADR-027](ADR-027-le-responsable-distribue-les-gestes.md), [ADR-049](ADR-049-le-carnet-des-partenaires.md)

## Contexte

L’alerte « Créance en retard » (ADR-012) prévient le membre de l’équipe, jamais
le client. Pour réclamer son argent, le gestionnaire ouvre WhatsApp, retrouve
le numéro, refait le compte des ventes impayées et tape le message. Personne ne
sait ensuite qui a relancé, ni quand : deux membres relancent le même client le
même jour, ou aucun.

Le carnet (ADR-049) donne enfin à chaque client une fiche, un téléphone au
format international et un reste dû par ferme. La relance peut s’appuyer
dessus.

Wousson n’a toujours ni canal d’envoi ni ordonnanceur. En ajouter un engagerait
un fournisseur payant, un numéro WhatsApp Business vérifié et une tâche qui
tourne sur toutes les organisations (ADR-012, contrainte 1 et 2).

## Décision

### Le message part du téléphone de l’utilisateur

**Wousson compose le message, l’utilisateur l’envoie.** Le bouton « Relancer »
ouvre WhatsApp (`wa.me`) ou l’application SMS (`sms:`), le message déjà écrit,
adressé au numéro de la fiche. L’utilisateur peut le retoucher, puis appuie
sur Envoyer. Le client reçoit le message d’un numéro qu’il connaît, celui de la
ferme, et non celui d’un inconnu.

Aucun fournisseur, aucun coût par message, aucun secret. Le geste est le même
sur Web, Android et iOS. Sur un ordinateur, `wa.me` ouvre WhatsApp Web.

**Une fiche sans téléphone ne se relance pas.** Le bouton reste visible,
désactivé, et dit pourquoi : « Ajoutez un numéro à la fiche ». Il ne disparaît
pas, sinon l’absence passerait pour un droit manquant.

### Une relance par client, toutes ses ventes

**Le message récapitule toutes les ventes impayées du client** dans les fermes
que le membre voit : date, ferme, reste dû de chaque vente, puis le total. Un
client qui a cinq ventes à crédit reçoit un message, pas cinq.

Le bouton vit sur la fiche client et sur chaque client de l’écran Créances.
Une vente ancienne sans fiche ne se relance pas : on la rattache d’abord
(ADR-049), et l’écran le propose.

**Le modèle est fixe**, écrit dans la langue du compte (ADR-022) : salutation,
nom du client, liste, total, nom de l’exploitation. Aucun réglage. Le
responsable qui veut un autre ton retouche le message avant de l’envoyer.

### Chaque relance laisse une trace

**`receivable_reminders` garde une ligne par relance** : client, canal
(`whatsapp` ou `sms`), montant dû au moment de la relance, auteur, date. La
fiche et l’écran Créances affichent la dernière : « Relancé il y a 3 jours
par Mariama ».

**La trace dit qu’une relance a été ouverte, pas qu’elle a été envoyée.**
Wousson ne voit pas ce que l’utilisateur fait dans WhatsApp. L’écran écrit
donc « relancé », jamais « reçu » ni « lu ».

**La ligne s’écrit avant d’ouvrir WhatsApp.** Si l’écriture échoue (réseau
coupé), l’écran le dit et n’ouvre rien : une relance sans trace recréerait le
doublon que la trace doit empêcher. Le montant est calculé par le serveur, à
partir de `sale_balances`, jamais transmis par le client.

**Une trace ne s’efface ni ne se modifie.** Aucune policy `update` ni
`delete`. Elle n’est pas financière : la clôture mensuelle (ADR-016) ne la
concerne pas.

**Deux appareils qui relancent en même temps écrivent deux lignes.** Aucune
n’est refusée : chacun a réellement relancé. L’écran prévient avant
d’ouvrir si une relance a eu lieu dans les dernières 24 heures, sans bloquer.
Un double appui sur le même appareil ne crée qu’une ligne : l’identifiant de
l’opération vient du client, et une contrainte d’unicité rend le rejeu inerte.

### Qui relance

**Relancer demande le bloc Ventes, ou le rôle de responsable.** Le gestionnaire
qui tient les ventes relance ses clients. Le responsable, à qui l’argent
revient, relance sans avoir besoin du bloc : relancer ne crée aucune écriture
comptable, et ADR-027 lui laisse la décision. Lire les traces suit la lecture
du carnet.

## Conséquences

* Aucun envoi automatique, aucune relance programmée. Si un jour Wousson envoie
  lui-même, ce sera un nouvel ADR, avec un fournisseur, et cette table en sera
  l’historique.
* Le message dépend de l’application installée sur l’appareil. Sans WhatsApp,
  le SMS reste proposé.
* L’alerte « Créance en retard » ne change pas. Elle mène désormais à la fiche
  du client, d’où l’on relance.
* Les montants du message sont ceux que le membre voit. Un gestionnaire limité
  à une ferme ne réclame pas la dette d’une autre ferme qu’il ne lit pas.

## Vérifications

Tests base :

* Un membre avec le bloc Ventes relance ; un responsable sans bloc relance ;
  un gestionnaire sans bloc est refusé. Un membre d’une autre organisation ne
  relance pas et ne lit pas les traces.
* Le montant enregistré égale le reste dû de `sale_balances`, limité aux fermes
  du membre. Un client qui ne doit rien ne se relance pas.
* Rejouer la même opération ne crée pas de seconde ligne.
* Aucune trace ne se modifie ni ne s’efface.

Côté application : le message liste chaque vente impayée et le total, dans
la langue du compte ; une fiche sans téléphone désactive le bouton et dit
pourquoi ; une écriture refusée n’ouvre pas WhatsApp.
