/**
 * Les textes des pages et de leur cadre : en-tête, pied de page, 404.
 *
 * Le contenu métier (fonctionnalités, guide, aide, légal) a ses propres
 * fichiers ; ceux-ci portent ce que les pages disaient en dur. Le français
 * est le modèle, `en/pages.ts` le suit clé pour clé (ADR-022).
 */

type Titled = { readonly title: string; readonly body: string };
type Meta = { readonly title: string; readonly description: string };

export type PageTexts = {
  readonly chrome: {
    readonly skipLink: string;
    readonly mainNav: string;
    readonly mainNavMobile: string;
    readonly menu: string;
    readonly signIn: string;
    readonly tryWousson: string;
    readonly footerTagline: string;
    readonly footerWhatsapp: string;
    readonly publishedBy: string;
    readonly breadcrumb: string;
    /** Devant le parcours du guide qui apprend le geste. */
    readonly inGuide: string;
    readonly pending: string;
    /** Le nom de la langue, écrit dans cette langue. */
    readonly languageName: string;
    readonly languageSwitch: string;
    readonly siteTitle: string;
    readonly ogLocale: string;
    /** Le bouton d’essai de l’accueil. */
    readonly ctaTry: (days: number) => string;
  };
  readonly home: {
    readonly meta: Meta;
    readonly heroTitle: string;
    readonly heroLead: string;
    readonly seeFeatures: string;
    readonly problemTitle: string;
    readonly problemLead: string;
    readonly problems: readonly Titled[];
    readonly solutionTitle: string;
    readonly solutionLead: string;
    /**
     * Un bénéfice par domaine. `slug` renvoie à `features.ts`, qui donne le
     * nom : un domaine inconnu arrête la construction.
     */
    readonly domains: readonly { slug: string; body: string }[];
    readonly resultsTitle: string;
    readonly results: readonly Titled[];
    readonly ctaTitle: string;
    readonly ctaBody: (trialDays: number) => string;
    readonly ctaWhatsapp: string;
  };
  readonly features: {
    readonly meta: Meta;
    readonly lead: string;
  };
  readonly about: {
    readonly meta: Meta;
    readonly title: string;
    readonly lead: string;
    readonly whoTitle: string;
    /** Le premier paragraphe reçoit le nom de l’éditeur. */
    readonly who: (publisher: string) => readonly string[];
    readonly promiseTitle: string;
    readonly promises: readonly Titled[];
  };
  readonly contact: {
    readonly meta: Meta;
    readonly title: string;
    readonly lead: string;
    readonly whatsappTitle: string;
    readonly whatsappBody: string;
    readonly emailTitle: string;
    readonly emailBody: string;
    readonly usersTitle: string;
    readonly usersBody: string;
  };
  /** La page que Paddle ouvre pour une transaction : elle n’est pas indexée. */
  readonly pay: {
    readonly meta: Meta;
    readonly title: string;
    readonly lead: string;
    readonly loading: string;
    readonly missingTitle: string;
    readonly missingBody: string;
    readonly unavailableTitle: string;
    readonly unavailableBody: string;
    readonly doneTitle: string;
    readonly doneBody: string;
    readonly openApp: string;
  };
  readonly pricing: {
    readonly meta: Meta;
    readonly title: string;
    readonly lead: string;
    readonly monthlyName: string;
    readonly perMonth: string;
    readonly monthlyNote: string;
    readonly yearlyName: string;
    readonly perYear: string;
    readonly yearlyNote: string;
    readonly vatNote: string;
    readonly includedTitle: string;
    readonly included: readonly string[];
    readonly trialTitle: string;
    readonly trialBody: (days: number) => string;
    readonly paymentTitle: string;
    readonly paymentBody: string;
    readonly endTitle: string;
    readonly endBody: string;
    readonly refundText: string;
    readonly refundLink: string;
    readonly termsLink: string;
    readonly cta: string;
    readonly demo: string;
  };
  readonly guide: {
    readonly meta: Meta;
    readonly title: string;
    readonly lead: string;
    readonly audiences: Readonly<
      Record<'manager' | 'lead', { label: string; intro: string }>
    >;
    readonly steps: (n: number) => string;
    readonly neighbours: string;
    readonly previous: string;
    readonly next: string;
    /** Devant la rubrique du centre d’aide liée au parcours. */
    readonly ifStuck: string;
    readonly allJourneys: string;
    readonly notFound: string;
  };
  readonly help: {
    readonly meta: Meta;
    readonly title: string;
    readonly lead: (n: number) => string;
    readonly answers: (n: number) => string;
    readonly notFoundTitle: string;
    readonly notFoundLead: string;
    readonly allCategories: string;
    readonly notFound: string;
  };
  readonly blog: {
    readonly meta: Meta;
    readonly title: string;
    readonly lead: string;
    /** Pour `Intl.DateTimeFormat` : la date à la façon de la langue. */
    readonly dateLocale: string;
    readonly published: (date: string) => string;
    readonly otherArticles: string;
    readonly notFound: string;
  };
  readonly legal: {
    readonly updated: string;
    readonly dateLocale: string;
    readonly others: string;
    /** Dit en tête d’un document traduit ; vide pour l’original. */
    readonly translationNotice: string;
    readonly notFound: string;
  };
  readonly notFound: {
    readonly title: string;
    readonly lead: string;
    readonly home: string;
  };
};

export const PAGES: PageTexts = {
  chrome: {
    skipLink: 'Aller au contenu',
    mainNav: 'Navigation principale',
    mainNavMobile: 'Navigation principale, mobile',
    menu: 'Menu',
    signIn: 'Se connecter',
    tryWousson: 'Essayer Wousson',
    footerTagline: 'Le logiciel de gestion des fermes avicoles pondeuses.',
    footerWhatsapp: 'Nous écrire sur WhatsApp',
    publishedBy: 'édité par',
    breadcrumb: 'Fil d’Ariane',
    inGuide: 'Dans le guide',
    pending: 'À renseigner',
    languageName: 'Français',
    languageSwitch: 'Langue',
    siteTitle: 'Wousson : gestion de fermes avicoles pondeuses',
    ogLocale: 'fr_FR',
    ctaTry: (days) => `Essayer ${days} jours`,
  },

  home: {
    meta: {
      title: 'Wousson : gestion de fermes avicoles pondeuses',
      description:
        'Wousson est un logiciel en ligne pour gérer un élevage de poules ' +
        'pondeuses : cheptel, ponte, stocks, dépenses, ventes et marges au ' +
        'même endroit.',
    },
    heroTitle: 'Pilotez votre ferme avicole. Maîtrisez enfin vos chiffres.',
    heroLead:
      'Wousson est un logiciel en ligne pour gérer votre élevage de poules ' +
      'pondeuses : la ponte, les stocks, les dépenses et les ventes au même ' +
      'endroit. Votre équipe saisit sur le terrain, vous voyez ce que ' +
      'chaque ferme produit et rapporte.',
    seeFeatures: 'Voir les fonctionnalités',
    problemTitle: 'La ferme tourne, ses chiffres beaucoup moins',
    problemLead:
      'Le travail est fait chaque jour. C’est sa trace qui se perd en route.',
    problems: [
      {
        title: 'Des stocks mal suivis',
        body:
          'On découvre que l’aliment manque le jour où le dernier sac est ' +
          'ouvert.',
      },
      {
        title: 'Des collectes oubliées',
        body:
          'Une journée notée sur un bout de papier, puis perdue. Le mois ne ' +
          'tombe plus juste.',
      },
      {
        title: 'Des dépenses dispersées',
        body:
          'Des reçus dans une poche, des achats de mémoire, rien au même ' +
          'endroit.',
      },
      {
        title: 'Une rentabilité difficile à calculer',
        body:
          'À la fin du mois, personne ne sait dire ce qu’a coûté une alvéole ' +
          'ni ce que la ferme a rapporté.',
      },
    ],
    solutionTitle: 'Six domaines, de la collecte à la marge',
    solutionLead:
      'Wousson reprend les gestes que la ferme fait déjà, et en tire le ' +
      'reste.',
    domains: [
      {
        slug: 'cheptel',
        body:
          'Arrivages, mortalités, réformes et mises en ponte se notent au ' +
          'jour le jour. L’effectif des poussins et des pondeuses suit.',
      },
      {
        slug: 'production',
        body:
          'La collecte du jour se saisit en alvéoles et en œufs à l’unité, ' +
          'avec les œufs cassés.',
      },
      {
        slug: 'aliment-stocks',
        body:
          'Chaque réception et chaque sortie d’aliment s’enregistre. Le stock ' +
          'restant s’affiche avant la saisie.',
      },
      {
        slug: 'depenses-ventes',
        body:
          'Ventes et dépenses saisies le jour où elles ont lieu, et ce qui ' +
          'reste à encaisser, client par client.',
      },
      {
        slug: 'pieces',
        body:
          'Facture, reçu, bon d’entrée et bon de sortie, numérotés et ' +
          'imprimés depuis l’opération qui les produit.',
      },
      {
        slug: 'indicateurs',
        body:
          'Le coût d’une alvéole et la marge nette, pour le jour, le mois ou ' +
          'l’année, en moins de trois clics.',
      },
    ],
    resultsTitle: 'Ce que vous y gagnez',
    results: [
      {
        title: 'Un historique fiable',
        body:
          'Comparez une journée, un mois ou une année à la précédente, sur ' +
          'des chiffres que personne n’a recopiés.',
      },
      {
        title: 'Des achats anticipés',
        body:
          'Une alerte prévient quand un stock passe sous son seuil : vous ' +
          'commandez avant la rupture.',
      },
      {
        title: 'Des décisions éclairées',
        body:
          'Repérez les mois où la marge progresse ou recule, et ce qui l’a ' +
          'fait bouger.',
      },
      {
        title: 'Plusieurs fermes, sans se déplacer',
        body:
          'Chaque membre de l’équipe saisit ce qui lui revient. Vous suivez ' +
          'toutes vos fermes sans les appeler une à une.',
      },
    ],
    ctaTitle: 'Prêt à voir clair dans vos chiffres ?',
    ctaBody: (trialDays) =>
      `Posez-nous vos questions sur WhatsApp, ou essayez Wousson ` +
      `${trialDays} jours sans carte bancaire.`,
    ctaWhatsapp: 'Nous contacter sur WhatsApp',
  },

  features: {
    meta: {
      title: 'Fonctionnalités',
      description:
        'Cheptel, production d’œufs, aliment et stocks, dépenses et ventes, ' +
        'créances, pièces, indicateurs et marges : ce que Wousson suit ' +
        'réellement.',
    },
    lead:
      'Six domaines, dans l’ordre de la journée d’une ferme : le cheptel ' +
      'd’abord, ce qu’il produit, ce qu’il consomme, puis l’argent.',
  },

  about: {
    meta: {
      title: 'À propos',
      description:
        'Pourquoi Wousson existe, ce que nous garantissons, et comment ' +
        'nous joindre.',
    },
    title: 'À propos de Wousson',
    lead:
      'Wousson existe pour qu’un éleveur de pondeuses sache, chaque jour, ' +
      'ce que sa ferme produit et ce qu’elle lui rapporte.',
    whoTitle: 'Qui sommes-nous',
    who: (publisher) => [
      `Wousson est conçu et édité par ${publisher}.`,
      'Nous travaillons au contact des éleveurs. Wousson sert chaque jour ' +
        'dans une ferme de pondeuses en activité, et c’est de là que ' +
        'viennent la plupart de ses évolutions.',
      'Nous ne vendons pas un logiciel généraliste repeint aux couleurs de ' +
        'la volaille. Nous construisons un outil pour un seul métier.',
    ],
    promiseTitle: 'Ce que nous garantissons',
    promises: [
      {
        title: 'Vos données restent les vôtres',
        body:
          'Ce que vous saisissez sert à votre ferme, et à rien d’autre. ' +
          'Chaque organisation ne voit que ses propres fermes, et l’équipe ' +
          'Wousson n’a pas accès à vos collectes, à vos ventes ni à vos ' +
          'marges.',
      },
      {
        title: 'Un chiffre juste, ou pas de chiffre',
        body:
          'Wousson refuse une saisie incohérente plutôt que de l’accepter en ' +
          'silence. Les chiffres se refont à partir de ce que votre équipe a ' +
          'saisi : personne ne les retape.',
      },
      {
        title: 'Simple d’abord',
        body:
          'Un écran de trop est un écran que personne n’ouvre. Chaque ' +
          'saisie tient en quelques gestes.',
      },
      {
        title: 'Vos données restent consultables',
        body:
          'Si l’abonnement s’arrête, seule la saisie s’arrête. Tout ce que ' +
          'vous avez enregistré reste lisible.',
      },
    ],
  },

  contact: {
    meta: {
      title: 'Contact',
      description:
        'Une question avant de commencer, un blocage, un règlement : ' +
        'écrivez à l’équipe Wousson sur WhatsApp ou par courriel.',
    },
    title: 'Nous contacter',
    lead: 'Une personne de l’équipe vous répond.',
    whatsappTitle: 'WhatsApp',
    whatsappBody: 'Le plus rapide pour une question.',
    emailTitle: 'Courriel',
    emailBody: 'Pour un document ou une demande écrite.',
    usersTitle: 'Vous utilisez déjà Wousson',
    usersBody: 'Les réponses aux blocages les plus courants.',
  },

  pay: {
    meta: {
      title: 'Paiement de l’abonnement',
      description: 'Page de paiement sécurisée de l’abonnement Wousson.',
    },
    title: 'Paiement de l’abonnement',
    lead: 'La page de paiement sécurisée s’ouvre ici. Vous n’avez rien à saisir sur cette page elle-même.',
    loading: 'Ouverture de la page de paiement en cours.',
    missingTitle: 'Aucun paiement à ouvrir',
    missingBody:
      'Ce lien ne désigne aucun paiement. Retournez dans l’application et choisissez votre formule depuis l’écran Abonnement.',
    unavailableTitle: 'La page de paiement n’a pas pu s’ouvrir',
    unavailableBody:
      'Vérifiez votre connexion et désactivez un éventuel bloqueur de publicités, puis rechargez cette page. Aucun paiement n’est confirmé depuis cette page.',
    doneTitle: 'Retour dans l’application',
    doneBody:
      'Cette page ne confirme rien. Rouvrez l’application : l’état de votre abonnement y est lu sur nos serveurs, et la confirmation peut prendre quelques instants.',
    openApp: 'Ouvrir l’application',
  },

  pricing: {
    meta: {
      title: 'Tarifs',
      description:
        'Wousson en formule mensuelle à 22 € HT ou annuelle à 220 € HT, ' +
        'tout compris, avec quatorze jours d’essai gratuit sans carte ' +
        'bancaire. Paiement sécurisé par Paddle.',
    },
    title: 'Tarifs',
    lead:
      'Un logiciel en ligne pour gérer votre élevage de poules pondeuses. ' +
      'Deux formules, les mêmes fonctionnalités.',
    monthlyName: 'Mensuel',
    perMonth: 'HT par mois',
    monthlyNote: 'Soit 26,40 € TTC par mois pour un client en France.',
    yearlyName: 'Annuel',
    perYear: 'HT par an',
    yearlyNote: 'Soit deux mois offerts par rapport à la formule mensuelle.',
    vatNote:
      'La TVA applicable est calculée selon le pays du client au moment du ' +
      'paiement.',
    includedTitle: 'Ce que comprennent les deux formules',
    included: [
      'La saisie de la ponte, chaque jour',
      'Le stock et la consommation d’aliment',
      'Les dépenses et les ventes',
      'Les marges et le coût de production',
      'Autant de fermes et de membres que nécessaire',
      'La saisie par WhatsApp',
      'L’export en PDF',
      'Le téléphone, la tablette et l’ordinateur',
    ],
    trialTitle: 'Quatorze jours d’essai',
    trialBody: (days) =>
      `${days} jours d’essai gratuit, sans carte bancaire, pour saisir vos ` +
      'collectes et voir vos premiers indicateurs. Sans engagement.',
    paymentTitle: 'Paiement sécurisé par Paddle',
    paymentBody:
      'Le paiement par carte est traité par Paddle, revendeur officiel de ' +
      'Wousson, qui émet la facture et applique la TVA. L’abonnement se ' +
      'renouvelle automatiquement et se résilie à tout moment depuis ' +
      'l’espace client.',
    endTitle: 'Sans abonnement',
    endBody:
      'Vos données restent consultables. Seule la saisie s’arrête, jusqu’au ' +
      'paiement.',
    refundText: 'Remboursement possible dans les quatorze jours :',
    refundLink: 'politique de remboursement',
    termsLink: 'conditions générales',
    cta: 'Commencer l’essai',
    demo: 'Tester la démo',
  },

  guide: {
    meta: {
      title: 'Guide d’utilisation',
      description:
        'Les parcours de Wousson, étape par étape : démarrer, saisir la ' +
        'collecte, suivre les stocks, lire les indicateurs.',
    },
    title: 'Guide d’utilisation',
    lead: 'Treize parcours, chacun mené du premier écran au résultat.',
    audiences: {
      manager: {
        label: 'Gestionnaire',
        intro:
          'La journée d’une ferme : collecte, mortalités, stocks, ventes et ' +
          'dépenses.',
      },
      lead: {
        label: 'Responsable',
        intro: 'Le pilotage de l’organisation et de ses fermes.',
      },
    },
    steps: (n) => `${n} étapes`,
    neighbours: 'Suite du parcours',
    previous: 'Précédent',
    next: 'Suivant',
    ifStuck: 'En cas de blocage',
    allJourneys: 'Tous les parcours',
    notFound: 'Parcours introuvable',
  },

  help: {
    meta: {
      title: 'Centre d’aide',
      description:
        'Réponses aux questions qui reviennent : connexion, cheptel, ' +
        'collecte, stocks, finances, utilisateurs.',
    },
    title: 'Centre d’aide',
    lead: (n) => `${n} réponses, classées par situation.`,
    answers: (n) => `${n} réponse${n > 1 ? 's' : ''}`,
    notFoundTitle: 'Vous ne trouvez pas votre réponse ?',
    notFoundLead:
      'Le guide d’utilisation décrit les parcours complets, étape par ' +
      'étape. Pour le reste, écrivez-nous sur WhatsApp.',
    allCategories: 'Toutes les rubriques',
    notFound: 'Rubrique introuvable',
  },

  blog: {
    meta: {
      title: 'Blog',
      description:
        'Des articles pour les éleveurs de pondeuses : la collecte, le ' +
        'cheptel, et ce que rapporte une alvéole.',
    },
    title: 'Blog',
    lead: 'Des articles courts pour mieux tenir sa ferme de pondeuses.',
    dateLocale: 'fr-FR',
    published: (date) => `Publié le ${date}`,
    otherArticles: 'Tous les articles',
    notFound: 'Article introuvable',
  },

  legal: {
    updated: 'Dernière mise à jour :',
    dateLocale: 'fr-FR',
    others: 'Autres documents',
    translationNotice: '',
    notFound: 'Document introuvable',
  },

  notFound: {
    title: 'Cette page n’existe pas',
    lead:
      'L’adresse demandée est introuvable. Elle a peut-être changé, ou le ' +
      'lien qui vous a mené ici est ancien.',
    home: 'Accueil',
  },
};
