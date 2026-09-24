/**
 * Ce que Wousson fait.
 *
 * SEUL CE QUI EST EN SERVICE FIGURE ICI. Une fonctionnalité qui n’existe
 * pas encore n’a pas d’entrée : on ne vend pas ce qu’on ne livre pas.
 *
 * Le découpage suit le métier, pas l’organisation du code.
 */

export type Feature = {
  readonly slug: string;
  readonly title: string;
  /** Une phrase : ce que la fonctionnalité fait pour l’exploitant. */
  readonly summary: string;
  /** Ce qu’elle couvre concrètement. Des faits, pas des arguments. */
  readonly details: readonly string[];
};

export type FeatureGroup = {
  readonly slug: string;
  readonly title: string;
  readonly intro: string;
  readonly features: readonly Feature[];

  /**
   * Le domaine a-t-il sa propre page ?
   *
   * SEULEMENT S’IL A DE QUOI LA REMPLIR. Une sous-page qui répète la carte
   * de la page mère dilue le référencement au lieu de le servir : `rules`
   * est ce qui justifie l’existence de la page.
   */
  readonly page?: {
    /** Les règles métier que ce domaine applique réellement. */
    readonly rules: readonly { title: string; body: string }[];
  };
};

export const FEATURE_GROUPS: readonly FeatureGroup[] = [
  {
    slug: 'cheptel',
    title: 'Gestion du cheptel',
    intro:
      'L’effectif se déduit des mouvements enregistrés : arrivages, ' +
      'mortalités, réformes et transferts.',
    page: {
      rules: [
        {
          title: 'L’effectif se refait à chaque consultation',
          body:
            'Le nombre affiché vient des mouvements enregistrés, pour les ' +
            'poussins comme pour les pondeuses.',
        },
        {
          title: 'On enregistre un événement, jamais un total',
          body:
            'Un arrivage, une mortalité ou une réforme se saisit avec sa ' +
            'date. L’effectif, lui, ne se saisit pas.',
        },
        {
          title: 'Une sortie ne peut pas dépasser ce qui est présent',
          body:
            'Wousson refuse une mortalité ou une réforme supérieure à ' +
            'l’effectif du jour.',
        },
        {
          title: 'Rien ne se supprime',
          body:
            'Une erreur se corrige, elle ne s’efface pas. Chaque saisie ' +
            'garde son auteur et sa date.',
        },
      ],
    },
    features: [
      {
        slug: 'effectif',
        title: 'Effectif en temps réel',
        summary:
          'Le nombre de poussins et de pondeuses présents, et les ' +
          'mouvements qui le font varier.',
        details: [
          'Effectif du moment par catégorie, âge du cheptel en semaines.',
          'Taux de mortalité du mois, par catégorie.',
          'Mouvements d’entrée et de sortie, listés séparément.',
        ],
      },
      {
        slug: 'mouvements',
        title: 'Arrivages, transferts, réformes',
        summary: 'Chaque variation du cheptel est un événement daté.',
        details: [
          'Mise en place initiale, renforts, transferts entre fermes, mise ' +
            'en ponte des poussins.',
          'Une sortie ne peut pas dépasser l’effectif présent.',
          'Le sens du mouvement se choisit avant la saisie.',
        ],
      },
      {
        slug: 'mortalite',
        title: 'Déclaration de mortalité',
        summary:
          'Saisie quotidienne du gestionnaire, avec la cause présumée quand ' +
          'elle est connue.',
        details: [
          'Compteurs à grands boutons.',
          'Causes proposées par organisation, et modifiables.',
          'Historique des déclarations.',
        ],
      },
    ],
  },

  {
    slug: 'production',
    title: "Production d'œufs",
    intro: 'Une collecte par ferme et par jour, sans contrainte d’horaire.',
    page: {
      rules: [
        {
          title: 'Une collecte par ferme et par jour',
          body:
            'Aucun horaire imposé. Une journée déjà enregistrée se corrige ; ' +
            'elle ne se saisit pas une seconde fois.',
        },
        {
          title: 'Le taux de ponte s’affiche pendant la saisie',
          body: 'Il apparaît dès que les œufs sont comptés.',
        },
        {
          title: 'Les cassés et les sales comptent à part',
          body: 'Ils se notent à la collecte, séparément des œufs vendables.',
        },
        {
          title: 'Le cahier se reprend en entier',
          body:
            'Une journée passée reste enregistrable, quelle que soit sa ' +
            'date. Seules une date future et un mois déjà clôturé sont ' +
            'refusés.',
        },
      ],
    },
    features: [
      {
        slug: 'collecte',
        title: 'Collecte quotidienne',
        summary: 'Saisie en alvéoles de 30 œufs, plus les œufs à l’unité.',
        details: [
          'Taux de ponte affiché pendant la saisie.',
          'Œufs cassés et sales comptés à part.',
          'Une journée manquée reste enregistrable, et le cahier des ' +
            'années précédentes se reprend.',
        ],
      },
      {
        slug: 'suivi',
        title: 'Suivi de la ponte',
        summary:
          'Œufs, alvéoles, taux de ponte et pertes, par jour, par mois ou ' +
          'par année.',
        details: [
          'Une période sans donnée vaut zéro et reste au tableau.',
          'Seul le gestionnaire saisit et corrige une collecte ; le ' +
            'responsable la consulte. Chaque saisie garde le nom de son ' +
            'auteur.',
        ],
      },
    ],
  },

  {
    slug: 'aliment-stocks',
    title: 'Aliment et stocks',
    intro: 'Les sorties, les réceptions et le stock restant de chaque article.',
    page: {
      rules: [
        {
          title: 'L’autonomie s’affiche en jours',
          body:
            'Chaque aliment affiche les jours qui restent avant la rupture, ' +
            'tenus à jour avec l’effectif de la ferme.',
        },
        {
          title: 'L’unité est celle de l’article',
          body:
            'Elle est fixée à la création de l’article et vaut pour chacun ' +
            'de ses mouvements.',
        },
        {
          title: 'Un mouvement se contre-passe, il ne se modifie pas',
          body:
            'La correction est un mouvement inverse, et les deux traces ' +
            'restent.',
        },
        {
          title: 'Le stock s’affiche avant la saisie',
          body:
            'Le gestionnaire voit ce qui reste du type choisi avant de ' +
            'saisir sa quantité.',
        },
      ],
    },
    features: [
      {
        slug: 'sorties',
        title: 'Sorties d’aliment',
        summary:
          'Ce que le gestionnaire distribue, avec le stock restant affiché ' +
          'avant la saisie.',
        details: [
          'L’unité est celle de l’article.',
          'Historique des sorties, du plus récent au plus ancien.',
          'Les réceptions s’enregistrent depuis les stocks.',
        ],
      },
      {
        slug: 'inventaire',
        title: 'Inventaire et réceptions',
        summary: 'Achats, pertes et corrections, tenus par le gestionnaire.',
        details: [
          'Un mouvement ne se modifie pas : il se contre-passe, et les deux ' +
            'traces restent.',
        ],
      },
    ],
  },

  {
    slug: 'depenses-ventes',
    title: 'Dépenses et ventes',
    intro:
      'Les ventes et les dépenses, saisies au moment où elles ont lieu, ' +
      'avec les justificatifs.',
    page: {
      rules: [
        {
          title: 'Deux des trois montants suffisent',
          body: 'Quantité, prix unitaire, total : le troisième se déduit.',
        },
        {
          title: 'Une dépense confirmée est figée',
          body:
            'Un brouillon se modifie librement ; une dépense confirmée ne ' +
            'change plus.',
        },
        {
          title: 'Deux devises ne s’additionnent pas',
          body: 'Chaque devise a son bloc et son total.',
        },
      ],
    },
    features: [
      {
        slug: 'ventes',
        title: 'Ventes',
        summary:
          'Œufs, poules de réforme, fiente. Le client se saisit au moment ' +
          'de la vente.',
        details: [
          'Quantité, unité, puis deux des trois montants.',
          'Le nom du client s’écrit au moment de la vente, sans répertoire ' +
            'à tenir.',
          'Règlement partiel accepté.',
        ],
      },
      {
        slug: 'depenses',
        title: 'Dépenses',
        summary:
          'Aliment, vétérinaire, transport, personnel, avec justificatifs.',
        details: [
          'Un brouillon se modifie, une dépense confirmée est figée.',
          'Justificatifs visibles de votre seule organisation.',
        ],
      },
    ],
  },

  {
    slug: 'creances',
    title: 'Créances',
    intro:
      'Ce qui a été vendu mais pas encore encaissé, avec le détail par ' +
      'client et la durée du retard.',
    page: {
      rules: [
        {
          title: 'Le règlement partiel est accepté',
          body:
            'Ce qui reste dû devient une créance. Ce qui est encaissé et ce ' +
            'qui reste dû se lisent séparément.',
        },
        {
          title: 'La plus ancienne en premier',
          body:
            'La liste est triée de la plus ancienne créance à la plus ' +
            'récente.',
        },
        {
          title: 'Nom, réglé, restant, durée',
          body:
            'Pour chaque créance : le client, ce qu’il a déjà versé, ce ' +
            'qu’il doit encore, et depuis quand.',
        },
      ],
    },
    features: [
      {
        slug: 'suivi-creances',
        title: 'Suivi des créances',
        summary:
          'Qui doit quoi, depuis combien de temps, et ce qui a déjà été ' +
          'réglé.',
        details: [
          'Nom du client, montant réglé, montant restant, durée de la ' +
            'créance.',
          'Triées de la plus ancienne à la plus récente.',
          'Le total dû se lit à côté des ventes et des dépenses de la ' +
            'période.',
        ],
      },
      {
        slug: 'encaissement',
        title: 'Encaissement',
        summary: 'Toucher une créance ouvre son règlement, total ou partiel.',
        details: [
          'Un versement partiel réduit le restant dû sans clore la créance.',
          'Chaque encaissement est daté.',
        ],
      },
    ],
  },

  {
    slug: 'pieces',
    title: 'Pièces et documents',
    intro:
      'Facture, reçu, bon d’entrée et bon de sortie, numérotés ' +
      'automatiquement et imprimés depuis l’écran où l’écriture existe ' +
      'déjà.',
    page: {
      rules: [
        {
          title: 'Une numérotation sans doublon ni trou',
          body:
            'Chaque nature de pièce a sa suite, par organisation et par ' +
            'exercice. Le numéro est attribué à la confirmation.',
        },
        {
          title: 'La suite repart au 1er janvier',
          body:
            'L’exercice est l’année civile. Un brouillon ne reçoit pas de ' +
            'numéro.',
        },
        {
          title: 'Une pièce incomplète le dit',
          body:
            'Tant que l’organisation n’a pas sa raison sociale, son NIF, ' +
            'son RCCM et son adresse, la pièce sort avec « Xxxxx » à la ' +
            'place et la mention « Mentions légales incomplètes ». Ces ' +
            'mentions sont saisies par Wousson.',
        },
        {
          title: 'C’est le gestionnaire qui émet',
          body:
            'Le responsable consulte les mêmes écritures, mais n’émet ' +
            'aucune pièce.',
        },
      ],
    },
    features: [
      {
        slug: 'facture-recu',
        title: 'Facture et reçu de paiement',
        summary:
          'Une vente confirmée donne sa facture, un encaissement son reçu.',
        details: [
          'La facture porte ce qui a été vendu, ce qui est déjà réglé, et ' +
            'le reste dû.',
          'Les montants viennent des écritures.',
          'Impression depuis le téléphone, la tablette et le navigateur.',
        ],
      },
      {
        slug: 'bons-de-stock',
        title: 'Bon d’entrée et bon de sortie',
        summary:
          'Chaque mouvement de stock sort son bon, avec l’auteur de la ' +
          'saisie.',
        details: [
          'Le sens du bon vient du type du mouvement.',
          'Le bon nomme la ferme, l’article, la quantité et son unité.',
        ],
      },
      {
        slug: 'identite-legale',
        title: 'Identité légale en tête de pièce',
        summary:
          'Raison sociale, forme juridique, NIF, RCCM, régime fiscal, ' +
          'adresse et contacts.',
        details: [
          'Saisie par Wousson à l’ouverture de l’organisation, consultable ' +
            'par le client.',
          'Si une mention manque, l’impression est refusée et la mention ' +
            'est nommée.',
        ],
      },
    ],
  },

  {
    slug: 'indicateurs',
    title: 'Indicateurs et marges',
    intro:
      'Le coût de production réel par alvéole et la marge nette se lisent ' +
      'en moins de trois clics.',
    page: {
      rules: [
        {
          title: 'Chaque chiffre se recalcule',
          body:
            'Effectifs, taux et marges se refont depuis les saisies à ' +
            'chaque consultation.',
        },
        {
          title: 'Jour, mois, année',
          body:
            'La période choisie vaut pour la production comme pour les ' +
            'finances.',
        },
        {
          title: 'Une période sans donnée vaut zéro et reste au tableau',
          body: 'Elle s’affiche à zéro au lieu de disparaître.',
        },
        {
          title: 'Le détail est ouvrable',
          body: 'Toucher un indicateur ouvre ce qui le compose.',
        },
      ],
    },
    features: [
      {
        slug: 'marges',
        title: 'Marge nette',
        summary:
          'Ce que la période a rapporté, avec le détail derrière le chiffre.',
        details: [
          'Sur la période choisie : jour, mois ou année.',
          'Chaque devise reste séparée.',
        ],
      },
      {
        slug: 'cout-alveole',
        title: 'Coût de production par alvéole',
        summary: 'Le coût réel d’une alvéole sur la période.',
        details: ['Sur la période choisie : jour, mois ou année.'],
      },
      {
        slug: 'periodes',
        title: 'Suivi par période',
        summary: 'Production et finances lues sur la même période.',
        details: [
          'Jour, mois ou année, le choix vaut pour les deux domaines.',
          'Une période sans donnée vaut zéro et reste au tableau.',
        ],
      },
      {
        slug: 'alertes',
        title: 'Alertes',
        summary:
          'Un stock sous son seuil, une créance en retard, une collecte ' +
          'non saisie.',
        details: [
          'Une alerte ne s’adresse qu’à son destinataire.',
          'Vous choisissez les alertes que vous recevez.',
        ],
      },
    ],
  },

  {
    slug: 'organisation',
    title: 'Fermes, équipes et permissions',
    intro: 'Une organisation, plusieurs fermes, et un rôle pour chaque membre.',
    features: [
      {
        slug: 'roles',
        title: 'Trois rôles',
        summary: 'Gestionnaire, responsable, et l’équipe Wousson.',
        details: [
          'Le gestionnaire saisit et tient les comptes ; le responsable ' +
            'consulte et décide.',
          'Un gestionnaire est rattaché à une ferme ; le responsable ' +
            'couvre l’organisation.',
          'Un membre qui part est désactivé ; ses saisies gardent son nom.',
        ],
      },
      {
        slug: 'abonnement',
        title: 'Abonnement et accès',
        summary:
          'Le plan, la période en cours et l’état du compte se lisent dans ' +
          'l’application.',
        details: [
          'Un abonnement échu suspend la saisie ; la consultation reste ' +
            'possible.',
          'Une saisie refusée affiche sa raison.',
        ],
      },
      {
        slug: 'isolation',
        title: 'Isolation des données',
        summary:
          'Les données d’une organisation ne sortent jamais de cette ' +
          'organisation.',
        details: [
          'Chaque organisation ne voit que ses propres fermes, quel que ' +
            'soit l’appareil utilisé.',
          'L’équipe Wousson n’a aucun accès direct aux données ' +
            'd’exploitation de ses clients.',
        ],
      },
    ],
  },
];

/** Les domaines mis en avant sur l’accueil. */
export const HOME_HIGHLIGHTS: readonly string[] = [
  'cheptel',
  'production',
  'aliment-stocks',
  'pieces',
  'indicateurs',
];
