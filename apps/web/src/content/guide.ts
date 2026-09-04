/**
 * Guide d'utilisation : « comment utiliser Wousson ».
 *
 * PÉDAGOGIQUE, PAS DÉPANNEUR. Le Centre d'aide répond à un problème ; le
 * guide apprend un geste. On ne les mélange pas : celui qui débute veut une
 * suite d'étapes, celui qui bloque veut une réponse immédiate.
 *
 * ORGANISÉ EN PARCOURS, chacun écrit pour le rôle qui l'accomplit. Un agent
 * terrain n'a que faire de la procédure d'invitation, et un responsable n'a
 * jamais compté d'œufs.
 *
 * Même architecture que le Centre d'aide : des données typées, versionnées.
 * Ajouter un parcours, c'est ajouter un objet.
 */

/** À qui ce parcours s'adresse. Sert d'étiquette, pas de filtre. */
export type GuideAudience =
  'Agent terrain' | 'Gestionnaire' | 'Responsable' | 'Tous';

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
    audience: 'Tous',
    steps: [
      {
        title: 'Ouvrir votre compte',
        body: [
          'Vous recevez une invitation du responsable de votre ' +
            "organisation. Elle vous rattache à une ferme, et c'est ce " +
            'rattachement qui décide de ce que vous voyez.',
          'Le lien fonctionne une seule fois et expire au bout de sept ' +
            'jours.',
        ],
      },
      {
        title: 'Reconnaître votre rôle',
        body: [
          'Wousson distingue quatre rôles, et chacun voit un produit ' +
            "différent. Ce n'est pas une hiérarchie : c'est une " +
            'répartition des gestes.',
          "L'agent terrain produit la donnée de base. Le gestionnaire tient " +
            'les comptes. Le responsable décide et lit les résultats.',
        ],
      },
      {
        title: 'Mettre le cheptel en place',
        body: [
          'Le responsable enregistre la mise en place initiale depuis ' +
            "l'onglet Effectif. C'est le premier événement de la ferme, et " +
            'tout se compte à partir de lui.',
          'Sans lui, aucune collecte ne peut être interprétée : un taux de ' +
            'ponte suppose de savoir combien il y a de poules.',
        ],
      },
    ],
  },
  {
    slug: 'tableau-de-bord',
    title: 'Comprendre votre tableau de bord',
    summary: 'Ce que chaque onglet répond, et pourquoi dans cet ordre.',
    audience: 'Tous',
    steps: [
      {
        title: 'Agent terrain',
        body: [
          'Collecte, Aliment, Historique, Compte.',
          "L'onglet Collecte ouvre sur ce que vous avez compté ces derniers " +
            'jours : ce voisinage vous dit si la journée est normale.',
        ],
      },
      {
        title: 'Gestionnaire',
        body: [
          'Activité, Stocks, Ventes, Dépenses, Compte.',
          "L'onglet Activité ne montre que ce qui cloche. Ce n'est pas un " +
            "tableau de bord : c'est une liste de choses à régler.",
        ],
      },
      {
        title: 'Responsable',
        body: [
          'Effectif, Finances, Production, Compte.',
          "L'ordre n'est pas anodin : un cheptel qui fond invalide tout ce " +
            'qui suit, et une trésorerie qui manque arrête la ferme avant ' +
            'que le taux de ponte ait le temps de compter.',
        ],
      },
    ],
  },
  {
    slug: 'gerer-le-cheptel',
    title: 'Gérer le cheptel',
    summary: "Arrivages, transferts, et lecture de l'effectif.",
    audience: 'Responsable',
    steps: [
      {
        title: 'Enregistrer un événement, pas un effectif',
        body: [
          'On écrit « 600 poules sont arrivées le 12 mars », jamais « il y ' +
            'a maintenant 9 400 poules ».',
          "C'est ce qui permet de répondre à « pourquoi », et pas seulement " +
            'à « combien ».',
        ],
      },
      {
        title: 'Arrivages et transferts',
        body: [
          "L'onglet Effectif porte Arrivages pour ce qui entre, et " +
            'Mouvements pour les transferts entre fermes.',
          'Le sens du mouvement se choisit avant la saisie : un transfert ' +
            "enregistré à l'envers fausse deux fermes à la fois.",
        ],
      },
    ],
  },
  {
    slug: 'enregistrer-les-mortalites',
    title: 'Enregistrer les mortalités',
    summary: 'Le geste quotidien, et pourquoi la cause compte.',
    audience: 'Agent terrain',
    steps: [
      {
        title: 'Déclarer',
        body: [
          "Onglet Mortalités, bouton en bas à droite. L'effectif présent " +
            'est rappelé avant la saisie.',
          'La cause présumée est facultative : une poule morte se constate, ' +
            'savoir pourquoi vient parfois plus tard.',
        ],
      },
      {
        title: 'Lire son historique',
        body: [
          "L'écran liste vos déclarations récentes. Trois poules un mardi " +
            "n'a pas le même sens après une semaine à zéro qu'après une " +
            'semaine à trente.',
        ],
      },
    ],
  },
  {
    slug: 'enregistrer-les-collectes',
    title: 'Enregistrer les collectes',
    summary: 'Une par jour, en alvéoles, rattrapable.',
    audience: 'Agent terrain',
    steps: [
      {
        title: 'Compter',
        body: [
          "Alvéoles de 30 d'abord, puis les œufs à l'unité : c'est ainsi " +
            "qu'on compte réellement dans un poulailler.",
          "Le taux de ponte s'affiche pendant la saisie. Il vous dit tout " +
            'de suite si la journée est normale.',
        ],
      },
      {
        title: 'Cassés et sales',
        body: [
          'Ils se comptent à part. Un œuf cassé EST produit : il compte ' +
            'dans le taux de ponte, mais pas dans ce qui se vend.',
        ],
      },
      {
        title: 'Rattraper une journée',
        body: [
          'Le sélecteur de date remonte trois mois par défaut. Une ' +
            'journée oubliée ne reste pas un trou définitif, et une ferme ' +
            'qui démarre peut saisir le cahier des mois précédents.',
          'Cette fenêtre se règle par organisation, entre une semaine et ' +
            'dix ans, et vaut pour toute saisie datée : collecte, cheptel, ' +
            'stock, dépense, vente. Demandez à Wousson si la vôtre ne ' +
            'remonte pas assez loin pour votre reprise de données.',
        ],
      },
    ],
  },
  {
    slug: 'suivre-la-production',
    title: 'Suivre la production',
    summary: 'Œufs, alvéoles, taux de ponte, par période.',
    audience: 'Responsable',
    steps: [
      {
        title: 'Choisir la maille',
        body: [
          'Jour, mois ou année. Le choix vaut pour la Production comme pour ' +
            'les Finances : on compare une période, pas un écran.',
        ],
      },
      {
        title: 'Lire une période vide',
        body: [
          'Une période sans donnée vaut zéro et reste au tableau. Ce zéro ' +
            "n'est vrai que si personne n'a ramassé : le laisser par oubli " +
            'fausse le taux de ponte de toute la semaine.',
        ],
      },
    ],
  },
  {
    slug: 'gerer-l-aliment',
    title: "Gérer l'aliment",
    summary: 'Sorties quotidiennes, réceptions, autonomie.',
    audience: 'Tous',
    steps: [
      {
        title: "Sortir de l'aliment",
        body: [
          "Onglet Aliment côté agent. Le stock du type choisi s'affiche " +
            "avant la saisie de la quantité : on décide en sachant ce qu'il " +
            'reste.',
          "L'agent sort de l'aliment, il n'en fait pas entrer. Une " +
            'livraison est enregistrée par le gestionnaire.',
        ],
      },
      {
        title: "Lire l'autonomie",
        body: [
          "« 340 kg » n'apprend rien ; « onze jours » dit quand commander.",
          "L'autonomie se calcule depuis la ration par poule et l'effectif " +
            'réel de la ferme.',
        ],
      },
    ],
  },
  {
    slug: 'gerer-les-ventes',
    title: 'Gérer les ventes',
    summary: 'Quantité, unité, montants, client, règlement.',
    audience: 'Gestionnaire',
    steps: [
      {
        title: 'Saisir une vente',
        body: [
          'Le produit, puis la quantité et son unité. Le client se saisit ' +
            "au moment de la vente : il n'y a pas de répertoire à tenir.",
        ],
      },
      {
        title: 'Les montants',
        body: [
          'Deux des trois montants suffisent : quantité, prix unitaire, ' +
            'total. Le troisième se déduit.',
          'Sur un marché on annonce « douze alvéoles pour 240 000 » ; le ' +
            'prix unitaire, on ne le calcule pas.',
        ],
      },
      {
        title: 'Le règlement',
        body: [
          "Un règlement partiel est accepté : c'est le cas le plus fréquent.",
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
    audience: 'Gestionnaire',
    steps: [
      {
        title: 'Brouillon puis confirmation',
        body: [
          'Un brouillon se reprend librement. Une dépense confirmée est ' +
            'figée : sans cela, une marge déjà lue pourrait changer après ' +
            'coup.',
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
    summary: 'Quatre pièces, numérotées par le serveur, imprimées en PDF.',
    audience: 'Gestionnaire',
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
          'Il est attribué par le serveur au moment de la confirmation, ' +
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
          'Une pièce sans émetteur identifiable aurait l’air officielle ' +
            'sans l’être, ce qui est pire que pas de pièce du tout.',
        ],
      },
    ],
  },
  {
    slug: 'consulter-les-indicateurs',
    title: 'Consulter les indicateurs',
    summary: 'Ce qui est calculé, et à partir de quoi.',
    audience: 'Responsable',
    steps: [
      {
        title: "Rien n'est stocké",
        body: [
          'Tous les chiffres se recalculent depuis les événements. Aucun ' +
            'compteur ne peut dériver en silence.',
        ],
      },
      {
        title: 'Ouvrir le détail',
        body: [
          "Dans l'onglet Finances, toucher un indicateur ouvre ce qui le " +
            'compose : les ventes derrière le total des ventes, le calcul ' +
            'derrière la marge.',
        ],
      },
    ],
  },
  {
    slug: 'comprendre-les-finances',
    title: 'Comprendre les finances',
    summary: 'Marge, coût par alvéole, créances.',
    audience: 'Responsable',
    steps: [
      {
        title: 'La marge',
        body: [
          'Ventes moins dépenses, sur la période choisie. Le détail est ' +
            'affiché pour que le calcul puisse être refait de tête.',
          "Une vente comptée mais non encore payée est un revenu ; c'est la " +
            'créance qui porte le décalage.',
        ],
      },
      {
        title: 'Le coût par alvéole',
        body: [
          "C'est le chiffre qui dit si la ferme gagne de l'argent. Il se " +
            "lit en un clic depuis l'onglet Finances.",
        ],
      },
    ],
  },
  {
    slug: 'gerer-les-utilisateurs',
    title: 'Gérer les utilisateurs et permissions',
    summary: 'Inviter, rattacher, changer un rôle, désactiver.',
    audience: 'Responsable',
    steps: [
      {
        title: 'Inviter',
        body: [
          'Compte, puis Utilisateurs. Choisissez le rôle, ' +
            'puis la ferme de rattachement.',
          'Un agent et un gestionnaire se rattachent à UNE ferme : sans ce ' +
            'rattachement, ils ouvriraient un produit vide.',
          "Un responsable couvre toute l'organisation. On ne lui donne pas " +
            'de ferme, cela le limiterait à celle-là.',
        ],
      },
      {
        title: "Retirer quelqu'un",
        body: [
          'On désactive, on ne supprime pas. Ses saisies gardent son nom, ' +
            'et son accès cesse immédiatement.',
        ],
      },
    ],
  },
];

export function findGuideJourney(slug: string): GuideJourney | undefined {
  return GUIDE_JOURNEYS.find((journey) => journey.slug === slug);
}
