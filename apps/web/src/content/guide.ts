/**
 * Guide d’utilisation : « comment utiliser Wousson ».
 *
 * PÉDAGOGIQUE, PAS DÉPANNEUR. Le Centre d’aide répond à un problème ; le
 * guide apprend un geste. On ne les mélange pas : celui qui débute veut une
 * suite d’étapes, celui qui bloque veut une réponse immédiate.
 *
 * ORGANISÉ EN PARCOURS, chacun écrit pour le rôle qui l’accomplit. Un
 * gestionnaire n’a que faire de la procédure d’invitation, et un responsable
 * n’a jamais compté d'œufs.
 *
 * Même architecture que le Centre d’aide : des données typées, versionnées.
 * Ajouter un parcours, c’est ajouter un objet.
 */

/**
 * À qui ce parcours s’adresse. Sert d’étiquette, pas de filtre.
 *
 * Une clé, pas un libellé : elle est la même dans les deux langues, et
 * `pages.ts` dit comment elle s’affiche.
 */
export type GuideAudience = 'all' | 'manager' | 'lead';

export type GuideStep = {
  readonly title: string;
  readonly body: readonly string[];
};

export type GuideJourney = {
  readonly slug: string;
  readonly title: string;
  readonly summary: string;
  readonly audience: GuideAudience;
  readonly steps: readonly GuideStep[];
};

export const GUIDE_JOURNEYS: readonly GuideJourney[] = [
  {
    slug: 'bien-demarrer',
    title: 'Bien démarrer avec Wousson',
    summary: 'De la première connexion à la première saisie.',
    audience: 'all',
    steps: [
      {
        title: 'Ouvrir votre compte',
        body: [
          'Vous recevez une invitation du responsable de votre ' +
            'organisation. Elle vous rattache à une ferme, et c’est ce ' +
            'rattachement qui décide de ce que vous voyez.',
          'Le lien fonctionne une seule fois et expire au bout de sept ' +
            'jours.',
        ],
      },
      {
        title: 'Reconnaître votre rôle',
        body: [
          'Une ferme connaît deux rôles, et chacun voit des écrans différents.',
          'Le gestionnaire fait tourner la ferme : il compte les œufs, ' +
            'déclare les mortalités, tient les stocks et les comptes. Le ' +
            'responsable décide et lit les résultats.',
        ],
      },
      {
        title: 'Mettre le cheptel en place',
        body: [
          'Le responsable enregistre la mise en place initiale depuis ' +
            'l’onglet Effectif. C’est le premier événement de la ferme.',
        ],
      },
    ],
  },
  {
    slug: 'tableau-de-bord',
    title: 'Comprendre votre tableau de bord',
    summary: 'Les onglets de chaque rôle.',
    audience: 'all',
    steps: [
      {
        title: 'Gestionnaire',
        body: [
          'Collecte, Stocks, Ventes, Dépenses, Compte.',
          'L’onglet Collecte ouvre sur les collectes des derniers jours.',
          'Mortalités, Aliment et Historique se trouvent sur la fiche ' +
            'Compte, dans « Autres fonctionnalités ».',
        ],
      },
      {
        title: 'Responsable',
        body: ['Effectif, Finances, Production, Compte.'],
      },
    ],
  },
  {
    slug: 'gerer-le-cheptel',
    title: 'Gérer le cheptel',
    summary: 'Arrivages, transferts, et lecture de l’effectif.',
    audience: 'lead',
    steps: [
      {
        title: 'Enregistrer un événement, pas un effectif',
        body: [
          'On écrit « 600 poules sont arrivées le 12 mars », jamais « il y ' +
            'a maintenant 9 400 poules ».',
        ],
      },
      {
        title: 'Arrivages et transferts',
        body: [
          'L’onglet Effectif porte Arrivages pour ce qui entre, et ' +
            'Mouvements pour les transferts entre fermes.',
          'Le sens du mouvement se choisit avant la saisie.',
        ],
      },
    ],
  },
  {
    slug: 'enregistrer-les-mortalites',
    title: 'Enregistrer les mortalités',
    summary: 'Déclarer une mortalité, relire l’historique.',
    audience: 'manager',
    steps: [
      {
        title: 'Déclarer',
        body: [
          'Écran Mortalités, depuis « Autres fonctionnalités » sur la fiche ' +
            'Compte. Bouton en bas à droite. L’effectif présent est rappelé ' +
            'avant la saisie.',
          'La cause présumée est facultative.',
        ],
      },
      {
        title: 'Lire son historique',
        body: ['L’écran liste vos déclarations récentes.'],
      },
    ],
  },
  {
    slug: 'enregistrer-les-collectes',
    title: 'Enregistrer les collectes',
    summary: 'Une par jour, en alvéoles, rattrapable.',
    audience: 'manager',
    steps: [
      {
        title: 'Compter',
        body: [
          'Alvéoles de 30 d’abord, puis les œufs à l’unité.',
          'Le taux de ponte s’affiche pendant la saisie.',
        ],
      },
      {
        title: 'Cassés et sales',
        body: ['Ils se comptent à part, séparément de ce qui part à la vente.'],
      },
      {
        title: 'Rattraper une journée',
        body: [
          'Le sélecteur de date remonte sans limite : une ferme qui démarre ' +
            'peut saisir le cahier des années précédentes.',
          'Seules une date future et une date dans un mois déjà clôturé ' +
            'sont refusées, pour toute saisie datée : collecte, cheptel, ' +
            'stock, dépense, vente.',
        ],
      },
    ],
  },
  {
    slug: 'suivre-la-production',
    title: 'Suivre la production',
    summary: 'Œufs, alvéoles, taux de ponte, par période.',
    audience: 'lead',
    steps: [
      {
        title: 'Choisir la maille',
        body: [
          'Jour, mois ou année. Le choix vaut pour la Production comme pour ' +
            'les Finances.',
        ],
      },
      {
        title: 'Lire une période vide',
        body: ['Une période sans donnée vaut zéro et reste au tableau.'],
      },
    ],
  },
  {
    slug: 'gerer-l-aliment',
    title: 'Gérer l’aliment',
    summary: 'Sorties quotidiennes et réceptions.',
    audience: 'all',
    steps: [
      {
        title: 'Sortir de l’aliment',
        body: [
          'Écran Aliment, côté gestionnaire. Le stock du type choisi ' +
            's’affiche avant la saisie de la quantité.',
          'Cet écran ne sert qu’à sortir. Une livraison s’enregistre depuis ' +
            'l’onglet Stocks.',
        ],
      },
    ],
  },
  {
    slug: 'gerer-les-ventes',
    title: 'Gérer les ventes',
    summary: 'Quantité, unité, montants, client, règlement.',
    audience: 'manager',
    steps: [
      {
        title: 'Saisir une vente',
        body: [
          'Le produit, puis la quantité et son unité. Le client se saisit au ' +
            'moment de la vente, sans répertoire à tenir.',
        ],
      },
      {
        title: 'Les montants',
        body: [
          'Deux des trois montants suffisent : quantité, prix unitaire, ' +
            'total. Le troisième se déduit.',
        ],
      },
      {
        title: 'Le règlement',
        body: [
          'Un règlement partiel est accepté.',
          'Ce qui reste dû devient une créance, et se retrouve dans la ' +
            'liste de relance.',
        ],
      },
    ],
  },
  {
    slug: 'gerer-les-depenses',
    title: 'Gérer les dépenses',
    summary: 'Brouillon, confirmation, justificatifs.',
    audience: 'manager',
    steps: [
      {
        title: 'Brouillon puis confirmation',
        body: [
          'Un brouillon se reprend librement. Une dépense confirmée est figée.',
        ],
      },
      {
        title: 'Justificatifs',
        body: [
          'Une pièce jointe se dépose sur une dépense. Elle reste privée et ' +
            'cloisonnée à votre organisation.',
        ],
      },
    ],
  },
  {
    slug: 'emettre-une-piece',
    title: 'Émettre une facture ou un reçu',
    summary: 'Quatre pièces, numérotées automatiquement, imprimées en PDF.',
    audience: 'manager',
    steps: [
      {
        title: 'Depuis l’écriture, jamais depuis un formulaire',
        body: [
          'Le bouton se trouve sur la vente, sur l’encaissement et sur le ' +
            'mouvement de stock. Rien ne se ressaisit : la pièce reprend ' +
            'les montants déjà enregistrés.',
          'Une vente doit être confirmée pour donner sa facture. Un ' +
            'brouillon n’a pas de numéro, et n’a donc pas de pièce.',
        ],
      },
      {
        title: 'Le numéro',
        body: [
          'Il est attribué automatiquement au moment de la confirmation, ' +
            'une seule fois, et ne change plus.',
          'La suite est propre à votre organisation et à la nature de la ' +
            'pièce. Elle repart au 1er janvier.',
        ],
      },
      {
        title: 'Si le bouton refuse d’imprimer',
        body: [
          'Il nomme ce qui manque à l’en-tête : raison sociale, NIF, RCCM ' +
            'ou adresse. Ces mentions sont saisies par Wousson, pas dans ' +
            'l’application : demandez-les-nous.',
        ],
      },
    ],
  },
  {
    slug: 'consulter-les-indicateurs',
    title: 'Consulter les indicateurs',
    summary: 'Lire les chiffres et ouvrir leur détail.',
    audience: 'lead',
    steps: [
      {
        title: 'Rien n’est stocké',
        body: ['Tous les chiffres se recalculent depuis les saisies.'],
      },
      {
        title: 'Ouvrir le détail',
        body: [
          'Dans l’onglet Finances, toucher un indicateur ouvre ce qui le ' +
            'compose.',
        ],
      },
    ],
  },
  {
    slug: 'comprendre-les-finances',
    title: 'Comprendre les finances',
    summary: 'Marge, coût par alvéole, créances.',
    audience: 'lead',
    steps: [
      {
        title: 'La marge',
        body: [
          'Ce que la période choisie a rapporté. Le détail s’affiche ' +
            'derrière le chiffre, dans l’application.',
        ],
      },
      {
        title: 'Le coût par alvéole',
        body: ['Il se lit en un clic depuis l’onglet Finances.'],
      },
    ],
  },
  {
    slug: 'gerer-les-utilisateurs',
    title: 'Gérer les utilisateurs et permissions',
    summary: 'Inviter, rattacher, changer un rôle, désactiver.',
    audience: 'lead',
    steps: [
      {
        title: 'Inviter',
        body: [
          'Compte, puis Utilisateurs. Choisissez le rôle, ' +
            'puis la ferme de rattachement.',
          'Un gestionnaire se rattache à une seule ferme.',
          'Un responsable couvre toute l’organisation ; il n’est rattaché à ' +
            'aucune ferme.',
        ],
      },
      {
        title: 'Retirer quelqu’un',
        body: [
          'On désactive, on ne supprime pas. Ses saisies gardent son nom, ' +
            'et son accès cesse immédiatement.',
        ],
      },
    ],
  },
];
