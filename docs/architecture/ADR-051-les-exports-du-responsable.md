# ADR-051 : Les exports du responsable

**Statut** : acceptée
**Date** : 2026-12-06
**Liée à** : [ADR-010](ADR-010-suivi-par-periode.md), [ADR-016](ADR-016-cloture-mensuelle.md), [ADR-022](ADR-022-deux-langues-francais-et-anglais.md), [ADR-026](ADR-026-ce-que-voit-l-equipe-wousson.md), [ADR-049](ADR-049-le-carnet-des-partenaires.md)

## Contexte

Les chiffres de Wousson ne quittent l’écran que par les quatre pièces
(facture, reçu, bons d’entrée et de sortie). Le comptable demande les
écritures du mois dans un tableur ; la banque demande un bilan imprimé ; un
client conteste sa dette et veut le détail par écrit.

Deux décisions attendaient ce chantier :

* l’ADR-026 promet un export CSV en libre-service, construit par
  l’application à partir de ce que les policies ouvrent déjà, sans fonction
  serveur ;
* l’ADR-016 a laissé le PDF du bilan en attente : la mise en page des pièces
  est faite pour un document commercial numéroté, pas pour un bilan.

## Décision

### Trois exports, au responsable seul

| Export | Format | Portée |
| --- | --- | --- |
| Écritures d’une période | CSV | Un mois ou une année, toutes les fermes de l’organisation |
| Bilan mensuel | PDF | Une ferme, un mois : ce que montre l’écran Bilan |
| Relevé de compte client | PDF | Un client, toutes ses ventes non soldées et leurs règlements |

**Seul le responsable exporte.** Un export sort de l’application toute une
comptabilité et des téléphones de clients ; il ne se retire plus. C’est une
décision, pas un geste de saisie (ADR-027). La permission `exports.create`
ne s’accorde qu’à lui.

**Aucune fonction serveur, aucun droit nouveau en base.** L’application
lit ce que les policies du responsable lui ouvrent déjà, et compose le
fichier sur l’appareil. La permission n’a donc pas de sonde de parité : elle
ne fait qu’afficher ou masquer un bouton. Un membre qui la contournerait
n’obtiendrait que ce qu’il lit déjà à l’écran.

**Le fichier parle la langue du compte** (ADR-022) : en-têtes de colonnes et
libellés. Les nombres et les dates du CSV gardent un seul format, celui
qu’attend un tableur réglé pour le point-virgule.

### Le CSV des écritures

**Une ligne par écriture** : vente, encaissement, dépense. Colonnes : type,
date, ferme, catégorie, désignation, client ou fournisseur, quantité, unité,
prix unitaire, montant, devise, statut, numéro de pièce, mode de règlement.

**Les brouillons n’y sont pas** : ils ne sont pas encore des écritures. Les
écritures annulées y sont, marquées « Annulée » : le comptable doit voir
qu’une facture numérotée a été annulée, sans quoi la numérotation aurait un
trou inexpliqué.

**Point-virgule, UTF-8 avec BOM, virgule décimale.** Le fichier s’ouvre d’un
double-clic dans Excel en français sans casser les accents ni les montants.
Pas de séparateur de milliers : un tableur le lirait comme du texte.

**Une cellule qui commence par `=`, `+`, `-` ou `@` est précédée d’une
apostrophe.** Un nom de client saisi `=HYPERLINK(...)` deviendrait sinon une
formule exécutée sur le poste du comptable.

### Le PDF du bilan et du relevé

**Une seconde mise en page, qui partage l’en-tête et le pied des pièces** :
même police (Inter), même identité d’entreprise, même avertissement de
mentions incomplètes (ADR-029). Le corps est fait de sections et de
tableaux, sans numéro, sans contrepartie, sans signatures.

**Le bilan reprend les chiffres que l’écran affiche**, calculés par
PostgreSQL (ADR-010) : ventes, dépenses par catégorie, marge, coût par
alvéole, état de clôture. S’il n’est pas clos, il le dit en tête : « Mois non
clôturé, chiffres provisoires ».

**Le relevé liste les ventes non soldées du client** dans toutes les fermes,
avec ce qui a été réglé et ce qui reste, puis le total dû à la date du
relevé. Il se tire depuis la fiche du client.

### Comment le fichier sort

Sur téléphone, la feuille de partage du système : enregistrer, envoyer par
WhatsApp, par courriel. `printing` la donne pour le PDF, `share_plus` pour le
CSV.

Sur le Web, un téléchargement, par `printing` dans les deux cas. `share_plus`
ouvrirait d’abord la feuille de partage du navigateur, et celle de Windows ne
propose pas d’enregistrer : le comptable sur PC n’aurait pas son fichier.

## Conséquences

* `share_plus` entre dans les dépendances. `printing` ne partage que du PDF.
* Pas d’Excel natif (`.xlsx`) : le CSV suffit au comptable et ne demande
  aucune bibliothèque.
* L’export complet de l’organisation (cheptel, collectes, stocks, tout
  l’historique) promis par l’ADR-026 reste à faire. Il réutilisera le même
  écrivain CSV.
* Un export reflète l’instant où il est tiré. Il ne se met pas à jour ;
  seul un mois clos garantit qu’il ne changera plus.

## Vérifications

* Le CSV d’un mois contient chaque vente, encaissement et dépense non
  brouillon, et rien d’autre ; ses totaux égalent ceux de l’écran.
* Une valeur contenant un point-virgule, un guillemet ou un retour à la ligne
  reste dans sa cellule. Une valeur qui commence par `=` est neutralisée ;
  un montant négatif reste un nombre.
* Le fichier commence par le BOM UTF-8 ; « Œufs » et « Condé » y survivent.
* Le bilan d’un mois ouvert porte la mention « provisoires ».
* Le reste dû du relevé égale celui de `sale_balances` pour ce client.
* Un gestionnaire ne voit aucun bouton d’export.
