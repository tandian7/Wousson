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
    readonly allFeatures: string;
    readonly ctaTitle: string;
    readonly ctaBody: string;
    readonly ctaWhatsapp: string;
    readonly ctaResources: string;
  };
  readonly features: {
    readonly meta: Meta;
    readonly lead: string;
    readonly trackTitle: string;
    readonly trackLead: string;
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
    readonly roles: readonly Titled[];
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
    footerTagline:
      'Gestion de fermes avicoles pondeuses, pour la Guinée et l’Afrique de ' +
      'l’Ouest.',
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
        'ferme avicole. Conçu pour la Guinée et l’Afrique de l’Ouest.',
    },
    heroTitle: 'Savoir ce que votre ferme produit, et ce qu’elle vous rapporte',
    heroLead:
      'Wousson suit une ferme de pondeuses au jour le jour : le cheptel, la ' +
      'ponte, les stocks et l’argent. Le coût de production par alvéole et ' +
      'la marge nette se lisent en moins de trois clics.',
    heroDevices:
      'Une seule application pour le téléphone, la tablette et l’ordinateur.',
    seeFeatures: 'Voir les fonctionnalités',
    trackTitle: 'Ce que vous suivez',
    trackLead: 'Sept domaines, de la collecte à la marge. En voici cinq.',
    allFeatures: 'Voir toutes les fonctionnalités',
    ctaTitle: 'Commencer avec Wousson',
    ctaBody:
      'Écrivez-nous sur WhatsApp : nous ouvrons votre organisation et vos ' +
      'fermes, puis chaque membre de l’équipe reçoit son invitation. Le ' +
      'guide explique ensuite chaque écran, rôle par rôle.',
    ctaWhatsapp: 'Écrire sur WhatsApp',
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
    lead: 'Sept domaines, de la collecte à la marge.',
    trackTitle: 'Ce que vous suivez',
    trackLead:
      'L’ordre suit la journée d’une ferme : le cheptel d’abord, ce qu’il ' +
      'produit, ce qu’il consomme, puis l’argent.',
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
    lead: 'Deux documents, deux usages.',
    guideDescription:
      'Comment se servir de Wousson, du premier écran au résultat. Treize ' +
      'parcours, chacun écrit pour le rôle qui l’accomplit : gestionnaire ' +
      'ou responsable.',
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
      'Certaines saisies sont refusées volontairement : une collecte par ' +
      'jour, un effectif qui ne se saisit pas, une dépense confirmée qui se ' +
      'fige. Le centre d’aide explique chacun de ces refus.',
  },

  about: {
    meta: {
      title: 'À propos',
      description:
        'Pour qui Wousson est conçu, ce qu’il garantit, et comment nous ' +
        'contacter.',
    },
    title: 'À propos de Wousson',
    lead:
      'Un logiciel de gestion pour les fermes avicoles pondeuses de Guinée ' +
      'et d’Afrique de l’Ouest.',
    forWhomTitle: 'Pour qui',
    forWhomLead:
      'Une exploitation où plusieurs personnes travaillent, avec des ' +
      'responsabilités différentes.',
    roles: [
      {
        title: 'Le gestionnaire',
        body:
          'Il fait tourner une ferme : il compte les œufs et les mortalités, ' +
          'tient les stocks, les ventes et les dépenses.',
      },
      {
        title: 'Le responsable',
        body:
          'Il gère l’ensemble des fermes de l’organisation, invite les ' +
          'membres et consulte les indicateurs consolidés.',
      },
    ],
    promiseTitle: 'Ce que Wousson garantit',
    promiseLead: 'Quatre engagements.',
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
        title: 'Le même outil sur tous vos écrans',
        body:
          'Le téléphone, la tablette et l’ordinateur ouvrent la même ' +
          'application, avec les mêmes chiffres.',
      },
      {
        title: 'Le produit dit quand il ne peut pas',
        body: 'Sans réseau, l’application l’affiche et n’enregistre rien.',
      },
    ],
    contactTitle: 'Nous contacter',
    usersTitle: 'Vous utilisez déjà Wousson',
    usersBody:
      'Le centre d’aide couvre les situations qui reviennent. Depuis ' +
      'l’application, l’écran Centre d’aide permet aussi de signaler un ' +
      'problème à l’administrateur de la plateforme.',
    billingTitle: 'Votre abonnement',
    billingBody: [
      'Pour régler ou prolonger un abonnement, écrivez sur WhatsApp au ',
      '. La période est prolongée dès réception du règlement.',
    ],
    discoverTitle: 'Vous découvrez le produit',
    discoverBody: ['Écrivez à ', '.'],
    publishedBy: (name, place) => `Wousson est édité par ${name}, ${place}.`,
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
