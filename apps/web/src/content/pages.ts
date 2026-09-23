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
    readonly pending: string;
    /** Le nom de la langue, écrit dans cette langue. */
    readonly languageName: string;
    readonly languageSwitch: string;
    readonly siteTitle: string;
    readonly ogLocale: string;
  };
  readonly home: {
    readonly meta: Meta;
    readonly heroTitle: string;
    readonly heroLead: string;
    readonly heroDevices: string;
    readonly seeFeatures: string;
    readonly trackTitle: string;
    readonly trackLead: string;
    readonly ctaTitle: string;
    readonly ctaBody: string;
    readonly ctaTry: string;
    readonly ctaResources: string;
  };
  readonly features: {
    readonly meta: Meta;
    readonly lead: string;
    readonly trackTitle: string;
    readonly count: (n: number) => string;
    readonly doTitle: string;
    readonly rulesTitle: string;
    readonly rulesLead: string;
    readonly allDomains: string;
    readonly notFound: string;
  };
  readonly resources: {
    readonly meta: Meta;
    readonly lead: string;
    readonly guideDescription: string;
    readonly guideCount: (n: number) => string;
    readonly helpDescription: string;
    readonly helpCount: (n: number) => string;
    readonly beginnerTitle: string;
    readonly beginnerBody: string;
    readonly beginnerAction: string;
    readonly stuckTitle: string;
    readonly stuckBody: string;
  };
  readonly about: {
    readonly meta: Meta;
    readonly title: string;
    readonly lead: string;
    readonly forWhomTitle: string;
    readonly forWhomLead: string;
    /** Vers le domaine qui détaille les rôles et les permissions. */
    readonly forWhomLink: string;
    readonly promiseTitle: string;
    readonly promiseLead: string;
    readonly principles: readonly Titled[];
    readonly contactTitle: string;
    readonly usersTitle: string;
    readonly usersBody: string;
    readonly billingTitle: string;
    /** Avant et après le numéro WhatsApp. */
    readonly billingBody: readonly [string, string];
    readonly discoverTitle: string;
    /** Avant l’adresse, puis après elle (l’éditeur suit). */
    readonly discoverBody: readonly [string, string];
    readonly publishedBy: (name: string, place: string) => string;
  };
  readonly pricing: {
    readonly meta: Meta;
    readonly title: string;
    readonly lead: string;
    readonly planName: string;
    readonly perMonth: string;
    /** Le prix hors Guinée, en euros. */
    readonly abroad: (eur: string) => string;
    readonly includedTitle: string;
    readonly included: readonly string[];
    readonly trialTitle: string;
    readonly trialBody: (days: number) => string;
    readonly paymentTitle: string;
    readonly paymentBody: string;
    readonly endTitle: string;
    readonly endBody: string;
    readonly cta: string;
    readonly question: string;
  };
  readonly guide: {
    readonly meta: Meta;
    readonly title: string;
    readonly lead: string;
    readonly audiences: Readonly<
      Record<'all' | 'manager' | 'lead', { label: string; intro: string }>
    >;
    readonly steps: (n: number) => string;
    readonly neighbours: string;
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
  readonly legal: {
    readonly meta: Meta;
    readonly title: string;
    readonly lead: (name: string, place: string) => string;
    readonly pending: (items: string) => string;
    readonly articles: (n: number) => string;
    readonly questions: string;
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
    pending: 'À renseigner',
    languageName: 'Français',
    languageSwitch: 'Langue',
    siteTitle: 'Wousson : gestion de fermes avicoles pondeuses',
    ogLocale: 'fr_FR',
  },

  home: {
    meta: {
      title: 'Wousson : gestion de fermes avicoles pondeuses',
      description:
        'Suivez le cheptel, la ponte, les stocks et les marges de votre ' +
        'ferme de pondeuses. Le coût de production par alvéole et la marge ' +
        'nette en moins de trois clics.',
    },
    heroTitle: 'Savoir ce que votre ferme produit, et ce qu’elle vous rapporte',
    heroLead:
      'Wousson suit une ferme de pondeuses au jour le jour : le cheptel, la ' +
      'ponte, les stocks et l’argent. Le coût de production par alvéole et ' +
      'la marge nette se lisent en moins de trois clics.',
    heroDevices:
      'Une seule application pour le téléphone, la tablette et l’ordinateur.',
    seeFeatures: 'Découvrir les fonctionnalités',
    trackTitle: 'Ce que Wousson couvre',
    trackLead: 'Cinq domaines parmi les sept, du cheptel à la marge.',
    ctaTitle: 'Commencer avec Wousson',
    ctaBody:
      'Créez votre compte et votre ferme en quelques minutes, puis invitez ' +
      'votre équipe. Quatorze jours d’essai, sans carte bancaire. Le guide ' +
      'explique ensuite chaque écran, rôle par rôle.',
    ctaTry: 'Créer mon compte',
    ctaResources: 'Guide et centre d’aide',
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
      'Sept domaines, dans l’ordre de la journée d’une ferme : le cheptel ' +
      'd’abord, ce qu’il produit, ce qu’il consomme, puis l’argent.',
    trackTitle: 'Ce que vous suivez',
    count: (n) => `${n} fonctionnalités`,
    doTitle: 'Ce que vous faites',
    rulesTitle: 'Les règles que Wousson applique',
    rulesLead:
      'Une saisie qui ne les respecte pas est refusée, avec la raison.',
    allDomains: 'Tous les domaines',
    notFound: 'Domaine introuvable',
  },

  resources: {
    meta: {
      title: 'Ressources',
      description:
        'Le guide d’utilisation pour apprendre Wousson, le centre d’aide ' +
        'pour résoudre un blocage.',
    },
    lead: 'Comment se servir de Wousson : deux documents, deux usages.',
    guideDescription:
      'Du premier écran au résultat. Chaque parcours est écrit pour le rôle ' +
      'qui l’accomplit : gestionnaire ou responsable.',
    guideCount: (n) => `${n} parcours`,
    helpDescription:
      'Une opération est refusée, un écran reste vide, un montant ne ' +
      'correspond pas. Des réponses courtes, classées par situation.',
    helpCount: (n) => `${n} réponses`,
    beginnerTitle: 'Vous débutez',
    beginnerBody:
      'Commencez par le parcours « Bien démarrer », puis lisez celui de ' +
      'votre rôle.',
    beginnerAction: 'Bien démarrer',
    stuckTitle: 'Quelque chose ne passe pas',
    stuckBody:
      'Certaines saisies sont refusées volontairement. Le centre d’aide ' +
      'explique chacun de ces refus ; la page Fonctionnalités porte les ' +
      'règles qui les produisent.',
  },

  about: {
    meta: {
      title: 'À propos',
      description:
        'Pour qui Wousson est conçu, ce qu’il garantit, et comment nous ' +
        'contacter.',
    },
    title: 'À propos de Wousson',
    lead: 'Un logiciel de gestion pour les fermes avicoles pondeuses.',
    forWhomTitle: 'Pour qui',
    forWhomLead:
      'Une exploitation avicole où plusieurs personnes travaillent, avec des ' +
      'responsabilités différentes : le gestionnaire tient une ferme au jour ' +
      'le jour, le responsable pilote l’organisation et ses fermes.',
    forWhomLink: 'Fermes, équipes et permissions',
    promiseTitle: 'Ce que Wousson garantit',
    promiseLead: 'Trois engagements.',
    principles: [
      {
        title: 'Vos données restent les vôtres',
        body: 'Chaque organisation ne voit que ses propres fermes.',
      },
      {
        title: 'Des chiffres recalculés',
        body:
          'L’effectif, le taux de ponte et les marges se recalculent à ' +
          'partir de ce que votre équipe a saisi.',
      },
      {
        title: 'Le produit dit quand il ne peut pas',
        body: 'Sans réseau, l’application l’affiche et n’enregistre rien.',
      },
    ],
    contactTitle: 'Nous contacter',
    usersTitle: 'Vous utilisez déjà Wousson',
    usersBody:
      'Le centre d’aide couvre les situations qui reviennent, et ' +
      'l’application permet de signaler un problème à l’administrateur de ' +
      'la plateforme.',
    billingTitle: 'Votre abonnement',
    billingBody: [
      'Pour régler ou prolonger un abonnement, écrivez sur WhatsApp au ',
      '. La période est prolongée dès réception du règlement.',
    ],
    discoverTitle: 'Vous découvrez le produit',
    discoverBody: ['Écrivez à ', '.'],
    publishedBy: (name, place) => `Wousson est édité par ${name}, ${place}.`,
  },

  pricing: {
    meta: {
      title: 'Tarifs',
      description:
        'Un seul abonnement Wousson, tout compris, avec quatorze jours ' +
        'd’essai sans carte bancaire.',
    },
    title: 'Tarifs',
    lead: 'Un seul abonnement, tout compris.',
    planName: 'Wousson',
    perMonth: 'par mois',
    abroad: (eur) => `ou ${eur} par mois hors de Guinée`,
    includedTitle: 'Ce que l’abonnement comprend',
    included: [
      'Toutes les fonctionnalités',
      'Autant de fermes et de membres que nécessaire',
      'Le téléphone, la tablette et l’ordinateur',
      'Le guide et le centre d’aide',
    ],
    trialTitle: 'L’essai',
    trialBody: (days) =>
      `${days} jours pour saisir vos collectes et voir vos premiers ` +
      'indicateurs. Aucune carte bancaire n’est demandée.',
    paymentTitle: 'Le règlement',
    paymentBody:
      'Par Orange Money ou par virement. À la fin de l’essai, écrivez-nous ' +
      'sur WhatsApp : l’abonnement est prolongé dès réception du règlement.',
    endTitle: 'Si vous ne réglez pas',
    endBody:
      'Vos données restent consultables. Seule la saisie s’arrête, ' +
      'jusqu’au règlement.',
    cta: 'Commencer l’essai',
    question: 'Poser une question',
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
      all: {
        label: 'Tous',
        intro: 'À lire en premier, quel que soit votre rôle.',
      },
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
    neighbours: 'Parcours voisins',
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
      'étape. Depuis l’application, l’écran Centre d’aide permet de ' +
      'signaler un problème à l’administrateur de la plateforme.',
    allCategories: 'Toutes les rubriques',
    notFound: 'Rubrique introuvable',
  },

  legal: {
    meta: {
      title: 'Informations légales',
      description:
        'Mentions légales, politique de confidentialité, conditions ' +
        'générales d’utilisation et politique relative aux cookies de ' +
        'Wousson, édité par Badiar Tech.',
    },
    title: 'Informations légales',
    lead: (name, place) =>
      `Wousson est édité par ${name}, structure privée établie à ${place}.`,
    pending: (items) =>
      `Certaines informations restent à communiquer par l’éditeur : ${items}. ` +
      'Elles sont signalées dans les documents concernés.',
    articles: (n) => `${n} articles`,
    questions: 'Pour toute question :',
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
