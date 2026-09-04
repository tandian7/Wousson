/**
 * Ce que Wousson fait, et ce qu'il ne fait pas encore.
 *
 * LE STATUT N'EST PAS DÉCORATIF. `CLAUDE.md` interdit de présenter comme
 * disponible ce qui ne l'est pas, et un site qui promet un encaissement
 * Mobile Money inexistant vend un produit que personne ne peut livrer.
 *
 * Chaque entrée porte donc son état RÉEL, vérifié contre le dépôt au moment
 * de l'écriture. Quand une fonctionnalité change d'état, on modifie ce
 * fichier, pas la page qui l'affiche.
 *
 * LE DÉCOUPAGE SUIT LE MÉTIER, pas l'organisation du code : le cheptel, la
 * ponte, l'aliment, l'argent qui entre et sort, ce qui reste dû, et ce que
 * tout cela donne une fois rapporté. Les concepts abandonnés du produit --
 * lot, bâtiment, base locale, synchronisation hors ligne -- n'apparaissent
 * nulle part, sauf pour dire qu'ils ont été retirés (ADR-008, ADR-009).
 */

export type FeatureStatus = 'available' | 'building' | 'planned';

export const STATUS_LABEL: Record<FeatureStatus, string> = {
  available: 'Disponible',
  building: 'En développement',
  planned: 'Prévu',
};

export type Feature = {
  readonly slug: string;
  readonly title: string;
  /** Une phrase : ce que la fonctionnalité fait pour l'exploitant. */
  readonly summary: string;
  readonly status: FeatureStatus;
  /** Ce qu'elle couvre concrètement. Des faits, pas des arguments. */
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
   * SEULEMENT S'IL A DE QUOI LA REMPLIR. Une sous-page qui répète la carte
   * de la page mère dilue le référencement au lieu de le servir : `rules`
   * est ce qui justifie l'existence de la page.
   */
  readonly page?: {
    /** Chapeau de la sous-page. Autre angle que `intro`, pas une redite. */
    readonly lead: string;
    /** Les règles métier que ce domaine applique réellement. */
    readonly rules: readonly { title: string; body: string }[];
  };
};

export const FEATURE_GROUPS: readonly FeatureGroup[] = [
  // -------------------------------------------------------------------
  {
    slug: 'cheptel',
    title: 'Gestion du cheptel',
    intro:
      "L'effectif n'est jamais stocké : il se recalcule à partir des " +
      'mouvements enregistrés. Un compteur ne peut donc pas dériver en ' +
      'silence, et chaque variation garde sa raison.',
    page: {
      lead:
        "La ferme porte l'effectif. Il n'y a ni lot ni bâtiment à créer " +
        'avant de suivre des poules : ce niveau ne correspondait pas au ' +
        'terrain, et il obligeait à fabriquer trois objets avant que le ' +
        'premier œuf puisse être compté.',
      rules: [
        {
          title: 'Effectif = initial + arrivages − mortalités − réformes',
          body:
            'Le nombre affiché est le résultat de ce calcul, refait à ' +
            'chaque lecture. Aucune ligne de la base ne contient « il y a ' +
            '9 400 poules » : cette phrase serait vraie un jour et fausse ' +
            'le lendemain sans que rien ne le signale.',
        },
        {
          title: 'On enregistre un événement, jamais un total',
          body:
            '« 600 poules sont arrivées le 12 mars » se saisit ; « il y a ' +
            "maintenant 9 400 poules » ne se saisit pas. C'est ce qui " +
            'permet de répondre à « pourquoi », et pas seulement à ' +
            '« combien ».',
        },
        {
          title: 'Une sortie ne peut pas dépasser ce qui est présent',
          body:
            'Le serveur refuse une mortalité ou une réforme supérieure à ' +
            "l'effectif du jour. Un refus signale presque toujours un " +
            'arrivage oublié, et vaut mieux qu’un effectif négatif que ' +
            'personne ne remarque.',
        },
        {
          title: 'Rien ne se supprime',
          body:
            "Une erreur se corrige, elle ne s'efface pas. L'historique " +
            'reste attribuable : on peut toujours dire qui a enregistré ' +
            'quoi, et quand.',
        },
      ],
    },
    features: [
      {
        slug: 'effectif',
        title: 'Effectif en temps réel',
        summary:
          'Combien de poules sont présentes, et ce qui fait bouger ce ' +
          'nombre.',
        status: 'available',
        details: [
          'Effectif du moment, âge du cheptel en semaines.',
          "Taux de mortalité du mois, rapporté à l'effectif de début de " +
            'période.',
          "Mouvements d'entrée et de sortie, listés séparément.",
        ],
      },
      {
        slug: 'mouvements',
        title: 'Arrivages, transferts, réformes',
        summary:
          'Chaque variation du cheptel est un événement daté, jamais une ' +
          "correction d'effectif.",
        status: 'available',
        details: [
          'Mise en place initiale, renforts, transferts entre fermes.',
          "Une sortie ne peut pas dépasser l'effectif présent.",
          'Le sens du mouvement se choisit avant la saisie : un transfert ' +
            "enregistré à l'envers fausse deux fermes à la fois.",
        ],
      },
      {
        slug: 'mortalite',
        title: 'Déclaration de mortalité',
        summary:
          "Le geste quotidien de l'agent, avec la cause présumée quand elle " +
          'est connue.',
        status: 'available',
        details: [
          'Compteurs à grands boutons : on saisit debout, dans un poulailler.',
          'Causes proposées par organisation, et modifiables.',
          'Historique des déclarations, pour situer la journée.',
        ],
      },
    ],
  },

  // -------------------------------------------------------------------
  {
    slug: 'production',
    title: "Production d'œufs",
    intro:
      "Une collecte par ferme et par jour, sans contrainte d'horaire : " +
      "l'agent ramasse quand il ramasse.",
    page: {
      lead:
        'La saisie suit le geste réel : des alvéoles de 30 œufs, puis les ' +
        "œufs à l'unité. Le produit s'adapte au métier, et non l'inverse.",
      rules: [
        {
          title: 'Une collecte par ferme et par jour',
          body:
            "Pas d'horaire imposé, pas de collecte du matin et du soir à " +
            'réconcilier. Si la journée est déjà enregistrée, quelqu’un a ' +
            'compté avant vous : on la corrige, on n’en crée pas une ' +
            'seconde.',
        },
        {
          title: 'Taux de ponte = œufs produits / poules présentes × 100',
          body:
            'Le taux se calcule pendant la saisie. « 907 œufs » ne dit ' +
            'rien à qui ne connaît pas son effectif de mémoire ; « 85 % » ' +
            'se juge immédiatement.',
        },
        {
          title: 'Les cassés et les sales comptent à part',
          body:
            'Un œuf cassé EST produit : il entre dans le taux de ponte, ' +
            'mais pas dans ce qui se vend. Les confondre fausse soit la ' +
            'performance du cheptel, soit le chiffre d’affaires.',
        },
        {
          title: 'Rattrapage réglable, trois mois par défaut',
          body:
            'Une journée manquée reste enregistrable. La fenêtre se règle ' +
            'par organisation, d’une semaine à dix ans, et le serveur la ' +
            'tient : elle vaut pour toute écriture datée, la collecte ' +
            'comme la dépense. Une exploitation qui arrive avec dix ans de ' +
            'cahier le reprend en entier, au lieu de commencer sa ' +
            'comptabilité après son poulailler.',
        },
      ],
    },
    features: [
      {
        slug: 'collecte',
        title: 'Collecte quotidienne',
        summary: "Saisie en alvéoles de 30 œufs, plus les œufs à l'unité.",
        status: 'available',
        details: [
          'Taux de ponte calculé pendant la saisie : 907 œufs ne dit rien, ' +
            '85 % si.',
          'Œufs cassés et sales comptés à part : ils sont produits, mais ne ' +
            'se vendent pas.',
          'Rattrapage de trois mois par défaut, réglable jusqu’à dix ans : ' +
            'une journée manquée reste enregistrable, et le cahier des ' +
            'années précédentes se reprend.',
        ],
      },
      {
        slug: 'suivi',
        title: 'Suivi de la ponte',
        summary:
          'Œufs, alvéoles, taux de ponte et pertes, par jour, par mois ou ' +
          'par année.',
        status: 'available',
        details: [
          'Une période sans donnée vaut zéro et reste au tableau : elle ne ' +
            'disparaît pas.',
          'Le taux de ponte se rapporte aux poules-jours, jamais à une ' +
            'moyenne de taux.',
          "Seul l'agent qui a saisi une collecte peut la corriger. C'est ce " +
            'qui donne une réponse à « qui a compté ces œufs ».',
        ],
      },
    ],
  },

  // -------------------------------------------------------------------
  {
    slug: 'aliment-stocks',
    title: 'Aliment et stocks',
    intro:
      "L'aliment est le premier poste de dépense d'une ferme de pondeuses. " +
      "Le suivre, c'est suivre la marge.",
    page: {
      lead:
        "Ce qui compte n'est pas le niveau du stock, c'est le temps qu'il " +
        'reste avant la rupture. « 340 kg » n’apprend rien ; « onze jours » ' +
        'dit quand commander.',
      rules: [
        {
          title: "L'autonomie se calcule, elle ne s'estime pas",
          body:
            "Depuis la ration configurée par poule et par jour et l'effectif " +
            'réel de la ferme. Une ration de 120 g et 9 400 poules donnent ' +
            'une consommation quotidienne, donc une date de rupture.',
        },
        {
          title: "L'unité est celle de l'article",
          body:
            "Elle est fixée à sa création. Sortir « 5 sacs » d'un stock " +
            'tenu en kilos ferait baisser le niveau de cinq, et ' +
            "l'inventaire serait faux sans qu'aucun contrôle ne s'en " +
            'aperçoive.',
        },
        {
          title: 'Un mouvement se contre-passe, il ne se modifie pas',
          body:
            'La correction est un mouvement inverse, et les deux traces ' +
            "restent. C'est ce qui permet de retrouver ce qui s'est " +
            'réellement passé, plutôt qu’un chiffre qui a changé sans ' +
            'explication.',
        },
        {
          title: 'Le stock se voit au moment de décider',
          body:
            "L'agent voit ce qui reste du type choisi avant de saisir sa " +
            'quantité, et pas ailleurs. Un tableau de stocks permanent ' +
            "n'est pas son travail ; savoir ce qu'il distribue, si.",
        },
      ],
    },
    features: [
      {
        slug: 'sorties',
        title: "Sorties d'aliment",
        summary:
          "Ce que l'agent distribue, avec le stock restant affiché avant la " +
          'saisie.',
        status: 'available',
        details: [
          "L'unité est celle de l'article : on ne sort pas des sacs d'un " +
            'stock tenu en kilos.',
          'Historique des sorties, du plus récent au plus ancien.',
          "L'agent sort de l'aliment ; les réceptions sont enregistrées par " +
            'le gestionnaire.',
        ],
      },
      {
        slug: 'inventaire',
        title: 'Inventaire et réceptions',
        summary: 'Achats, pertes et corrections, tenus par le gestionnaire.',
        status: 'available',
        details: [
          "Autonomie en jours calculée depuis la ration et l'effectif : " +
            "« 340 kg » n'apprend rien, « onze jours » dit quand commander.",
          'Un mouvement ne se modifie pas : il se contre-passe, et les deux ' +
            'traces restent.',
        ],
      },
    ],
  },

  // -------------------------------------------------------------------
  {
    slug: 'depenses-ventes',
    title: 'Dépenses et ventes',
    intro:
      'Ce qui entre et ce qui sort, saisi au moment où ça se passe, avec ' +
      'les justificatifs.',
    page: {
      lead:
        'La saisie est calquée sur la façon dont une vente se conclut ' +
        'réellement : on annonce un total pour une quantité, et le prix ' +
        'unitaire, on ne le calcule pas.',
      rules: [
        {
          title: 'Deux des trois montants suffisent',
          body:
            'Quantité, prix unitaire, total : le troisième se déduit. Sur ' +
            'un marché on dit « douze alvéoles pour 240 000 », pas « douze ' +
            'alvéoles à 20 000 pièce ».',
        },
        {
          title: 'Le serveur recalcule le total',
          body:
            'Quantité × prix unitaire, avec un prix arrondi au centième. ' +
            "« 100 000 pour 3 sacs » donne 33 333,33 l'unité, donc " +
            "99 999,99 au total : l'écart est affiché sous le champ plutôt " +
            'que corrigé en silence.',
        },
        {
          title: 'Une dépense confirmée est figée',
          body:
            'Un brouillon se reprend librement ; une dépense confirmée ne ' +
            'change plus. Sans cela, une marge déjà lue et communiquée ' +
            'pourrait changer après coup.',
        },
        {
          title: 'Deux devises ne s’additionnent pas',
          body:
            "Un total mélangeant francs guinéens et euros aurait l'air " +
            'juste et serait faux, sans que rien ne le signale. Chaque ' +
            'devise a son bloc et son total.',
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
        status: 'available',
        details: [
          'Quantité, unité, puis deux des trois montants : le troisième se ' +
            'déduit.',
          "Pas de répertoire de clients à tenir : le nom s'écrit au moment " +
            'de la vente.',
          "Règlement partiel accepté : c'est le cas le plus fréquent sur un " +
            'marché.',
        ],
      },
      {
        slug: 'depenses',
        title: 'Dépenses',
        summary:
          'Aliment, vétérinaire, transport, personnel, avec justificatifs.',
        status: 'available',
        details: [
          'Un brouillon se reprend, une dépense confirmée est figée : une ' +
            'marge ne change pas après coup.',
          'Justificatifs stockés de façon privée, cloisonnés par ' +
            'organisation.',
        ],
      },
    ],
  },

  // -------------------------------------------------------------------
  {
    slug: 'creances',
    title: 'Créances',
    intro:
      'Ce qui a été vendu mais pas encore encaissé, avec le détail par ' +
      'client et la durée du retard.',
    page: {
      lead:
        'Une vente à crédit sur un marché se retient de tête, puis se ' +
        's’oublie. La trésorerie manque sans qu’on sache où elle est ' +
        'passée : les créances existent pour que la réponse soit lisible.',
      rules: [
        {
          title: 'Le règlement partiel est la norme',
          body:
            'On encaisse rarement la totalité au moment de la vente. Ce qui ' +
            'reste dû devient une créance ; le reste est déjà en caisse, et ' +
            'les deux se lisent séparément.',
        },
        {
          title: 'La plus ancienne en premier',
          body:
            "C'est l'ordre de relance, et c'est celui de la liste. Trier " +
            'par montant mettrait en avant une créance récente au détriment ' +
            'de celle qui traîne depuis quatre mois.',
        },
        {
          title: 'Nom, réglé, restant, durée',
          body:
            'Quatre colonnes, et rien de plus. Pour appeler un client, il ' +
            'faut savoir qui, combien il a déjà versé, ce qu’il doit ' +
            'encore, et depuis quand.',
        },
        {
          title: 'Une créance est un revenu, pas une entrée de caisse',
          body:
            'Une vente comptée mais non payée entre dans la marge de la ' +
            'période. La créance porte le décalage entre le résultat et la ' +
            'trésorerie, au lieu de le masquer.',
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
        status: 'available',
        details: [
          'Nom du client, montant réglé, montant restant, durée de la ' +
            'créance.',
          'Triées de la plus ancienne à la plus récente, ordre de relance.',
          'Le total dû est lisible à côté des ventes et des dépenses de la ' +
            'période.',
        ],
      },
      {
        slug: 'encaissement',
        title: 'Encaissement',
        summary: 'Toucher une créance ouvre son règlement, total ou partiel.',
        status: 'available',
        details: [
          'Un versement partiel réduit le restant dû sans clore la créance.',
          'Chaque encaissement est un événement daté : on sait quand le ' +
            'client a payé.',
        ],
      },
    ],
  },

  // -------------------------------------------------------------------
  {
    slug: 'pieces',
    title: 'Pièces et documents',
    intro:
      'Facture, reçu, bon d’entrée et bon de sortie, numérotés par le ' +
      'serveur et imprimés depuis l’écran où l’écriture existe déjà.',
    page: {
      lead:
        'Un document qui ne quitte pas l’écran ne prouve rien à une banque ' +
        'ni à la DGI. Les quatre pièces sortent des écritures déjà ' +
        'saisies : elles ne recalculent rien, et ne se ressaisissent nulle ' +
        'part.',
      rules: [
        {
          title: 'Le numéro vient du serveur, jamais de l’appareil',
          body:
            'Un compteur par organisation, par nature de pièce et par ' +
            'exercice attribue le numéro au moment de la confirmation. ' +
            'Deux appareils qui confirment au même instant obtiennent deux ' +
            'numéros distincts, et une écriture qui porterait son propre ' +
            'numéro est refusée.',
        },
        {
          title: 'La suite repart au 1er janvier',
          body:
            'L’exercice est l’année civile. Un brouillon ne reçoit pas de ' +
            'numéro : le lui donner ouvrirait un trou dans la suite le ' +
            'jour où il est abandonné, et une suite trouée se fait rejeter ' +
            'en bloc.',
        },
        {
          title: 'Rien ne s’imprime sans émetteur identifiable',
          body:
            'Tant que l’organisation n’a pas sa raison sociale, son NIF, ' +
            'son RCCM et son adresse, l’application refuse d’émettre et ' +
            'nomme ce qui manque. Ces mentions sont saisies par Wousson : ' +
            'un NIF corrigé après coup contredirait les pièces déjà ' +
            'remises.',
        },
        {
          title: 'C’est le gestionnaire qui émet',
          body:
            'Y compris sur un mouvement saisi par l’agent. Celui qui tient ' +
            'les pièces n’est pas celui qui a compté : ouvrir le bouton à ' +
            'tous mélangerait qui a enregistré la vente et qui en sort la ' +
            'facture.',
        },
      ],
    },
    features: [
      {
        slug: 'facture-recu',
        title: 'Facture et reçu de paiement',
        summary:
          'Une vente confirmée donne sa facture, un encaissement son reçu.',
        status: 'available',
        details: [
          'La facture porte l’état net de la vente : ce qui a été vendu, ce ' +
            'qui est déjà réglé, et le reste dû.',
          'Les montants viennent des écritures. Une pièce qui recalculerait ' +
            'son total finirait par contredire la base.',
          'Le même bouton imprime sur le téléphone, la tablette et le ' +
            'navigateur.',
        ],
      },
      {
        slug: 'bons-de-stock',
        title: 'Bon d’entrée et bon de sortie',
        summary:
          'Chaque mouvement de stock sort son bon, avec l’auteur de la ' +
          'saisie.',
        status: 'available',
        details: [
          'Le sens du bon vient du type du mouvement, jamais du signe de ' +
            'la quantité.',
          'Le bon nomme la ferme, l’article, la quantité et son unité.',
        ],
      },
      {
        slug: 'identite-legale',
        title: 'Identité légale en tête de pièce',
        summary:
          'Raison sociale, forme juridique, NIF, RCCM, régime fiscal, ' +
          'adresse et contacts.',
        status: 'available',
        details: [
          'Saisie par Wousson à l’ouverture de l’organisation, lisible par ' +
            'le client.',
          'Un bouton qui refuse d’imprimer dit exactement quelle mention ' +
            'manque, et à qui la demander.',
        ],
      },
    ],
  },

  // -------------------------------------------------------------------
  {
    slug: 'indicateurs',
    title: 'Indicateurs et marges',
    intro:
      'Le coût de production réel par alvéole et la marge nette se lisent ' +
      'en moins de trois clics.',
    page: {
      lead:
        "Le calcul n'est pas difficile, il est fastidieux — et donc il " +
        "n'est pas fait. L'exploitant sait combien il vend, rarement " +
        'combien il gagne. Ces écrans existent pour cela.',
      rules: [
        {
          title: 'Aucun agrégat n’est stocké',
          body:
            'Effectifs, taux et marges se recalculent depuis les événements ' +
            'à chaque lecture. Un chiffre affiché est toujours la somme de ' +
            'ce qui a été saisi, jamais une valeur recopiée qui aurait pu ' +
            'dériver.',
        },
        {
          title: 'Jour, mois, année',
          body:
            'La maille choisie vaut pour la production comme pour les ' +
            'finances : on compare une période, pas un écran.',
        },
        {
          title: 'Une période sans donnée vaut zéro et reste au tableau',
          body:
            "Elle ne disparaît pas. Ce zéro n'est vrai que si personne n'a " +
            'ramassé : le laisser par oubli fausse le taux de ponte de ' +
            'toute la semaine, et il vaut mieux le voir.',
        },
        {
          title: 'Le détail est ouvrable',
          body:
            'Toucher un indicateur ouvre ce qui le compose : les ventes ' +
            'derrière le total des ventes, le calcul derrière la marge. Un ' +
            'chiffre qu’on ne peut pas refaire ne se vérifie pas.',
        },
      ],
    },
    features: [
      {
        slug: 'marges',
        title: 'Marge nette',
        summary:
          'Ventes moins dépenses, avec le détail qui permet de refaire le ' +
          'calcul.',
        status: 'available',
        details: [
          'Sur la période choisie : jour, mois ou année.',
          'Plusieurs devises restent séparées : additionner deux monnaies ' +
            "produit un nombre qui n'existe pas.",
        ],
      },
      {
        slug: 'cout-alveole',
        title: 'Coût de production par alvéole',
        summary:
          "Le chiffre qui dit si la ferme gagne de l'argent, et sur quoi.",
        status: 'available',
        details: [
          'Rapporté à une alvéole de 30 œufs, sur la période choisie.',
          "Croise l'aliment consommé, le cheptel présent et la ponte : le " +
            'calcul que personne ne refait chaque semaine à la main.',
        ],
      },
      {
        slug: 'periodes',
        title: 'Suivi par période',
        summary:
          'Production et finances lues à la même maille, pour être ' +
          'comparables.',
        status: 'available',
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
        status: 'available',
        details: [
          'Chacun ne reçoit que ce qui le concerne : un agent de terrain ' +
            "n'est pas prévenu d'un impayé.",
          'Vous choisissez ce dont vous voulez être prévenu, et le réglage ' +
            "coupe l'alerte à la source.",
          "Dans l'application pour l'instant : le courriel reste à " +
            'brancher.',
        ],
      },
    ],
  },

  // -------------------------------------------------------------------
  {
    slug: 'organisation',
    title: 'Fermes, équipes et permissions',
    intro:
      'Une organisation, plusieurs fermes, et des rôles qui suivent le ' +
      'geste plutôt que le rang.',
    features: [
      {
        slug: 'roles',
        title: 'Quatre rôles, quatre métiers',
        summary:
          "Agent terrain, gestionnaire, responsable, et l'équipe Wousson.",
        status: 'available',
        details: [
          "Un geste appartient à un seul rôle : l'agent compte, le " +
            'gestionnaire tient les comptes, le responsable décide.',
          'Un agent et un gestionnaire sont rattachés à une ferme ; le ' +
            "responsable couvre l'organisation.",
          'Personne ne se supprime : un membre qui part est désactivé, ses ' +
            'saisies gardent son nom.',
        ],
      },
      {
        slug: 'abonnement',
        title: 'Abonnement et accès',
        summary:
          'Le plan, la période en cours et l’état du compte se lisent dans ' +
          'l’application.',
        status: 'available',
        details: [
          'Un abonnement échu suspend la saisie, jamais la lecture : les ' +
            'chiffres déjà enregistrés restent consultables.',
          'La règle est tenue par le serveur, et elle dit pourquoi elle ' +
            'refuse au lieu de renvoyer une erreur muette.',
        ],
      },
      {
        slug: 'isolation',
        title: 'Isolation des données',
        summary:
          "Les données d'une organisation ne sortent jamais de cette " +
          'organisation.',
        status: 'available',
        details: [
          'La séparation est tenue par la base de données, pas par ' +
            "l'interface.",
          "L'équipe Wousson n'a aucun accès direct aux données " +
            "d'exploitation de ses clients.",
        ],
      },
    ],
  },

  // -------------------------------------------------------------------
  {
    slug: 'a-venir',
    title: 'Ce qui arrive',
    intro:
      'Le produit est en service ; ces trois points ne le sont pas encore. ' +
      'Les nommer évite de les découvrir après signature.',
    features: [
      {
        slug: 'paiements',
        title: 'Paiement en ligne de l’abonnement',
        summary:
          'L’offre, la période et l’état du compte sont en service ; ' +
          'l’encaissement depuis l’application reste à brancher.',
        status: 'building',
        details: [
          'Orange Money, MTN Money, Wave, virement et carte bancaire sont ' +
            'déjà les moyens que le catalogue reconnaît.',
          'Le règlement se fait aujourd’hui directement avec Wousson, qui ' +
            'enregistre le paiement et prolonge la période.',
        ],
      },
      {
        slug: 'alertes-par-courriel',
        title: 'Alertes par courriel',
        summary:
          "Les alertes existent dans l'application ; les recevoir par " +
          'courriel reste à brancher.',
        status: 'building',
        details: [
          "L'envoi engage un fournisseur et un coût par message.",
          'Vos réglages sont déjà conservés : le jour où le canal existe, ' +
            'ils s’appliquent sans que vous ayez à les refaire.',
        ],
      },
      {
        slug: 'hors-ligne',
        title: 'Fonctionnement hors ligne',
        summary: 'Retiré du produit, et son retour se décidera explicitement.',
        status: 'planned',
        details: [
          "L'application écrit directement sur le serveur et le dit quand " +
            'elle ne peut pas.',
          "Elle ne fait jamais semblant d'avoir enregistré : une saisie " +
            'confirmée est acquise.',
        ],
      },
    ],
  },
];

/** Les domaines qui ont leur propre page. */
export const FEATURE_PAGES = FEATURE_GROUPS.filter(
  (group) => group.page !== undefined,
);

export function findFeatureGroup(slug: string): FeatureGroup | undefined {
  return FEATURE_GROUPS.find((group) => group.slug === slug);
}

/** Les domaines mis en avant sur l'accueil. */
export const HOME_HIGHLIGHTS: readonly string[] = [
  'cheptel',
  'production',
  'aliment-stocks',
  'pieces',
  'indicateurs',
];
