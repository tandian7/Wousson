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
export type GuideAudience = 'manager' | 'lead';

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

/**
 * Ce qui prolonge un parcours hors du guide : la rubrique du centre d’aide
 * qui explique ses refus. Par slug, donc commun aux deux langues ;
 * `content/index.ts` vérifie que chaque cible existe.
 */
export const GUIDE_RELATED: Readonly<
  Record<string, { readonly help?: string }>
> = {
  'enregistrer-les-collectes': { help: 'collecte' },
  'enregistrer-les-mortalites': { help: 'cheptel' },
  'gerer-l-aliment': { help: 'stocks' },
  'gerer-les-ventes': { help: 'finances' },
  'gerer-les-depenses': { help: 'finances' },
  'emettre-une-piece': { help: 'pieces' },
  'gerer-le-cheptel': { help: 'cheptel' },
  'suivre-la-production': { help: 'collecte' },
  'comprendre-les-finances': { help: 'finances' },
  'gerer-les-utilisateurs': { help: 'utilisateurs' },
};

/**
 * L’ORDRE EST CELUI DE LA LECTURE. Les parcours du gestionnaire dans
 * l’ordre de ses onglets, puis ceux du responsable dans l’ordre des siens.
 * Chaque page propose le suivant sur le chemin de son rôle.
 */
export const GUIDE_JOURNEYS: readonly GuideJourney[] = [
  {
    slug: 'enregistrer-les-collectes',
    title: 'Enregistrer les collectes',
    summary: 'Une par jour et par ferme, en alvéoles, rattrapable.',
    audience: 'manager',
    steps: [
      {
        title: 'Ouvrir la saisie',
        body: [
          'Onglet Collecte, bouton « Collecte » en bas à droite. La collecte ' +
            'd’aujourd’hui est proposée ; « Changer » choisit un autre jour.',
          'Le geste demande le bloc Collecte et cheptel, que le responsable ' +
            'attribue.',
        ],
      },
      {
        title: 'Compter',
        body: [
          'Les alvéoles de 30 d’abord, puis les œufs à l’unité. Le total et ' +
            'le taux de ponte s’affichent pendant la saisie.',
        ],
      },
      {
        title: 'Les œufs cassés',
        body: ['Ils se comptent à part, séparément de ce qui part à la vente.'],
      },
      {
        title: 'Rattraper ou corriger une journée',
        body: [
          'Le sélecteur de date remonte sans limite : une ferme qui démarre ' +
            'peut saisir le cahier des années précédentes. Seules une date ' +
            'future et une date dans un mois clôturé sont refusées.',
          'Une collecte mal saisie se corrige ou s’efface depuis Historique, ' +
            'tant que son mois est ouvert.',
        ],
      },
    ],
  },
  {
    slug: 'enregistrer-les-mortalites',
    title: 'Enregistrer les mortalités',
    summary: 'Déclarer une mortalité, par catégorie, et la corriger.',
    audience: 'manager',
    steps: [
      {
        title: 'Déclarer',
        body: [
          'Écran Mortalités, dans « Autres fonctionnalités » de l’onglet ' +
            'Compte. Bouton en bas à droite.',
          'Choisissez la catégorie, poussins ou pondeuses : l’effectif ' +
            'présent de cette catégorie est rappelé avant la saisie. La ' +
            'cause présumée est facultative.',
        ],
      },
      {
        title: 'Relire et effacer',
        body: [
          'L’écran liste vos déclarations récentes. Une déclaration erronée ' +
            's’efface tant que son mois est ouvert ; l’effacement reste ' +
            'tracé.',
        ],
      },
    ],
  },
  {
    slug: 'gerer-l-aliment',
    title: 'Gérer l’aliment',
    summary: 'Sorties quotidiennes, livraisons, seuil d’alerte.',
    audience: 'manager',
    steps: [
      {
        title: 'Sortir de l’aliment',
        body: [
          'Onglet Stocks, bouton Sortie. Choisissez l’aliment et le motif : ' +
            'consommation, perte, ajustement ou transfert. Le stock de ' +
            'l’article s’affiche avant la saisie de la quantité, et une ' +
            'sortie qui le dépasse est refusée.',
        ],
      },
      {
        title: 'Enregistrer une livraison',
        body: [
          'Enregistrez l’achat dans Dépenses, catégorie Aliment : ' +
            'l’article, ce qui a été livré, le montant. L’aliment entre en ' +
            'stock en même temps que la dépense. Le geste demande le bloc ' +
            'Dépenses.',
        ],
      },
      {
        title: 'Être prévenu avant la rupture',
        body: [
          'Donnez un seuil d’alerte à l’article. Sous ce seuil, une alerte ' +
            'vous prévient.',
        ],
      },
    ],
  },
  {
    slug: 'gerer-les-ventes',
    title: 'Gérer les ventes',
    summary: 'Quantité, unité, montants, client, règlement, carnet.',
    audience: 'manager',
    steps: [
      {
        title: 'Saisir une vente',
        body: [
          'Onglet Ventes. Le produit, puis la quantité et son unité. Tapez ' +
            'les premières lettres du client : sa fiche se propose, avec son ' +
            'téléphone et le dernier prix pratiqué.',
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
          'Un règlement partiel est accepté. Ce qui reste dû devient une ' +
            'créance, et se retrouve dans l’écran Créances.',
          'Une vente à crédit demande la fiche du client. Payée comptant, ' +
            'un nom tapé suffit.',
        ],
      },
      {
        title: 'Le carnet',
        body: [
          'Finances, puis Carnet. Chaque fiche montre ce que le client a ' +
            'acheté, ce qu’il doit encore, ferme par ferme, et son dernier ' +
            'achat. Une fiche fournisseur montre ses dépenses et ses prix.',
          'Les noms déjà tapés sur des ventes y sont proposés : une fiche ' +
            'se crée d’un geste et reprend ces ventes. Deux fiches en double ' +
            'se fusionnent.',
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
          'Onglet Dépenses. Un brouillon ne compte pas encore dans les ' +
            'totaux ; une dépense confirmée, si.',
          'Tant que son mois est ouvert, une dépense confirmée se modifie ' +
            'ou s’annule. Une fois le mois clôturé par le responsable, plus ' +
            'rien n’y change.',
        ],
      },
      {
        title: 'Justificatifs',
        body: [
          'Photographiez le reçu en saisissant la dépense, ou plus tard : ' +
            'l’icône de la ligne ouvre ses justificatifs. Cinq au plus par ' +
            'dépense, en plein écran d’un geste.',
          'Le filtre « Sans justificatif » montre les dépenses à compléter. ' +
            'Une pièce s’ajoute même sur un mois clôturé ; elle ne se retire ' +
            'que tant que le mois est ouvert. Une dépense annulée garde la ' +
            'sienne.',
          'Les pièces restent privées : seuls les membres qui voient la ' +
            'ferme de la dépense les ouvrent.',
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
        title: 'Si la pièce porte « Xxxxx »',
        body: [
          'Il manque une mention à l’en-tête : raison sociale, NIF, RCCM ' +
            'ou adresse. La pièce sort quand même, marquée « Mentions ' +
            'légales incomplètes ». Le responsable les complète dans ' +
            'Paramètres, rubrique Entreprise ; la pièce suivante les porte.',
        ],
      },
    ],
  },
  {
    slug: 'gerer-le-cheptel',
    title: 'Gérer le cheptel',
    summary: 'Arrivages, réformes, transferts, mise en ponte.',
    audience: 'lead',
    steps: [
      {
        title: 'Enregistrer un événement, pas un effectif',
        body: [
          'On écrit « 600 pondeuses sont arrivées le 12 mars », jamais « il ' +
            'y a maintenant 9 400 poules ». L’onglet Cheptel tient ' +
            'l’effectif des poussins et des pondeuses à partir de ces ' +
            'événements.',
        ],
      },
      {
        title: 'Arrivages, réformes et transferts',
        body: [
          'Écran Arrivages pour ce qui entre, écran Mouvements pour les ' +
            'réformes et les transferts entre fermes. Chaque mouvement ' +
            'précise sa catégorie, poussins ou pondeuses.',
        ],
      },
      {
        title: 'La mise en ponte',
        body: [
          'Le jour où des poussins commencent à pondre, une mise en ponte ' +
            'les fait passer en pondeuses. Le total ne change pas, seule la ' +
            'catégorie change.',
          'C’est un geste du bloc Collecte et cheptel : attribuez-le-vous ' +
            'si vous le faites vous-même.',
        ],
      },
    ],
  },
  {
    slug: 'suivre-la-production',
    title: 'Suivre la ponte',
    summary: 'Œufs, alvéoles, taux de ponte, par période.',
    audience: 'lead',
    steps: [
      {
        title: 'Choisir la période',
        body: [
          'Onglet Ponte. Jour, mois ou année : le choix vaut aussi pour ' +
            'l’onglet Argent.',
        ],
      },
      {
        title: 'Lire une période vide',
        body: ['Une période sans donnée vaut zéro et reste au tableau.'],
      },
      {
        title: 'En direct',
        body: [
          'L’écran se met à jour dès qu’une collecte de la ferme est ' +
            'enregistrée, sans le recharger.',
        ],
      },
    ],
  },
  {
    slug: 'comprendre-les-finances',
    title: 'Comprendre les finances et les indicateurs',
    summary: 'L’argent du mois, la marge, le coût par alvéole, la clôture.',
    audience: 'lead',
    steps: [
      {
        title: 'L’accueil',
        body: [
          'L’onglet Accueil dit si tout va bien et porte l’argent du mois : ' +
            'ventes, dépenses et marge.',
        ],
      },
      {
        title: 'La marge et le coût par alvéole',
        body: [
          'Écrans Marges et Bilan mensuel, dans « Autres fonctionnalités ». ' +
            'Toucher un chiffre ouvre ce qui le compose. Tous se refont à ' +
            'partir des saisies.',
        ],
      },
      {
        title: 'Clôturer le mois',
        body: [
          'Depuis le Bilan mensuel. Une fois clôturé, plus personne n’écrit ' +
            'dans ce mois, et il ne se rouvre pas : vérifiez-le avant.',
        ],
      },
    ],
  },
  {
    slug: 'gerer-les-utilisateurs',
    title: 'Gérer les utilisateurs et leurs gestes',
    summary: 'Inviter, attribuer des blocs de gestes, désactiver.',
    audience: 'lead',
    steps: [
      {
        title: 'Inviter',
        body: [
          'Écran Utilisateurs, dans « Autres fonctionnalités ». Choisissez ' +
            'le rôle, puis la ferme de rattachement d’un gestionnaire. Un ' +
            'responsable couvre toute l’organisation.',
        ],
      },
      {
        title: 'Attribuer les gestes',
        body: [
          'Chaque membre, vous compris, reçoit des blocs : Collecte et ' +
            'cheptel, Aliment et stocks, Ventes et encaissements, Dépenses.',
          'Sans aucun bloc, un membre lit tout et ne saisit rien : un ' +
            'associé, un comptable.',
          'Gérer les membres, clôturer un mois, l’abonnement et les ' +
            'réglages restent au responsable. Pour les partager, nommez un ' +
            'second responsable.',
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
