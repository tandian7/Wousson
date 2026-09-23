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
    /** « Suivant : Gérer le cheptel ». La ponctuation change avec la langue. */
    readonly labelled: (label: string, title: string) => string;
    /** Devant le parcours du guide qui apprend le geste. */
    readonly inGuide: string;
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
    readonly nextDomain: string;
    readonly notFound: string;
  };
  readonly resources: {
    readonly meta: Meta;
    readonly lead: string;
    readonly guideTagline: (n: number) => string;
    readonly guideDescription: string;
    readonly guideAction: string;
    readonly helpTagline: string;
    readonly helpDescription: (n: number) => string;
    readonly helpAction: string;
    readonly beginnerTitle: string;
    /** Avant, sur et après le nom du parcours, mis en gras. */
    readonly beginnerBody: readonly [string, string, string];
    readonly beginnerAction: string;
    readonly stuckTitle: string;
    readonly stuckBody: string;
  };
  readonly about: {
    readonly meta: Meta;
    readonly title: string;
    readonly lead: string;
    readonly storyTitle: string;
    readonly story: readonly string[];
    readonly fieldTitle: string;
    readonly field: readonly Titled[];
    readonly beliefsTitle: string;
    readonly beliefs: readonly Titled[];
    readonly whoTitle: string;
    /** Le premier paragraphe reçoit le nom de l’éditeur. */
    readonly who: (publisher: string) => readonly string[];
    readonly promiseTitle: string;
    readonly promises: readonly Titled[];
    readonly contactTitle: string;
    readonly whatsappTitle: string;
    readonly whatsappBody: string;
    readonly emailTitle: string;
    readonly emailBody: string;
    readonly usersTitle: string;
    readonly usersBody: string;
    readonly ctaTitle: string;
    readonly ctaBody: (days: number) => string;
    readonly ctaPricing: string;
  };
  readonly pricing: {
    readonly meta: Meta;
    readonly title: string;
    readonly lead: string;
    readonly planName: string;
    readonly perMonth: string;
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
    labelled: (label, title) => `${label} : ${title}`,
    inGuide: 'Dans le guide',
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
    ctaResources: 'Bien démarrer avec le guide',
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
    nextDomain: 'Domaine suivant',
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
    guideTagline: (n) =>
      `${n} parcours pour maîtriser Wousson, étape par étape.`,
    guideDescription:
      'Du premier écran aux opérations quotidiennes, chaque parcours vous ' +
      'accompagne selon votre rôle : gestionnaire ou responsable.',
    guideAction: 'Commencer le guide',
    helpTagline:
      'Une réponse quand quelque chose ne fonctionne pas comme prévu.',
    helpDescription: (n) =>
      `Retrouvez ${n} réponses aux situations courantes : opération ` +
      'refusée, écran vide, montant incorrect ou problème de saisie.',
    helpAction: 'Consulter le centre d’aide',
    beginnerTitle: 'Vous débutez ?',
    beginnerBody: [
      'Commencez par ',
      'Bien démarrer',
      ', puis choisissez le parcours correspondant à votre rôle.',
    ],
    beginnerAction: 'Bien démarrer',
    stuckTitle: 'Vous rencontrez un problème ?',
    stuckBody:
      'Vérifiez d’abord le Centre d’aide. Si vous ne trouvez pas la réponse ' +
      'à votre situation, contactez-nous directement.',
  },

  about: {
    meta: {
      title: 'À propos',
      description:
        'Pourquoi Wousson existe, ce que nous croyons, ce que nous ' +
        'garantissons, et comment nous joindre.',
    },
    title: 'À propos de Wousson',
    lead:
      'Wousson existe pour qu’un éleveur de pondeuses sache, chaque jour, ' +
      'ce que sa ferme produit et ce qu’elle lui rapporte.',
    storyTitle: 'Pourquoi Wousson',
    story: [
      'Dans beaucoup de fermes, la collecte d’œufs se note dans un cahier, ' +
        'les achats d’aliment sur des reçus, les ventes de mémoire. Chaque ' +
        'journée est suivie, mais personne ne voit l’ensemble.',
      'À la fin du mois, la question la plus simple reste sans réponse : ' +
        'combien m’a coûté une alvéole, et combien ai-je vraiment gagné ?',
      'Un tableur aide un temps. Puis il faut le tenir à jour, le partager, ' +
        'retrouver la bonne version. Et une formule cassée ne prévient ' +
        'personne.',
      'Wousson reprend ce que la ferme fait déjà : compter les œufs, noter ' +
        'les pertes, sortir l’aliment, vendre, payer. À partir de ces ' +
        'gestes, il calcule le reste.',
    ],
    fieldTitle: 'Pensé pour la vie d’une ferme',
    field: [
      {
        title: 'Plusieurs personnes, des rôles clairs',
        body:
          'Le gestionnaire saisit la journée, le responsable suit les ' +
          'résultats de toutes ses fermes.',
      },
      {
        title: 'Une saisie qui ressemble au terrain',
        body: 'Les œufs se comptent en alvéoles de 30, puis à l’unité.',
      },
      {
        title: 'Un cahier qui se rattrape',
        body: 'Une journée oubliée se saisit après coup, même des mois plus tard.',
      },
      {
        title: 'Un réseau qui coupe',
        body:
          'L’application le dit tout de suite, au lieu de faire semblant ' +
          'd’avoir enregistré.',
      },
      {
        title: 'Téléphone, tablette ou ordinateur',
        body: 'Une seule application, les mêmes chiffres partout.',
      },
    ],
    beliefsTitle: 'Ce que nous croyons',
    beliefs: [
      {
        title: 'La ferme appartient à l’éleveur, ses chiffres aussi',
        body: 'Ce que vous saisissez sert à votre ferme, et à rien d’autre.',
      },
      {
        title: 'Un chiffre faux est pire qu’aucun chiffre',
        body:
          'Une décision prise sur une marge fausse coûte cher. Wousson ' +
          'refuse une saisie incohérente plutôt que de l’accepter en silence.',
      },
      {
        title: 'Simple d’abord',
        body:
          'Un écran de trop est un écran que personne n’ouvre. Chaque ' +
          'saisie tient en quelques gestes.',
      },
      {
        title: 'Le coût par alvéole avant tout',
        body:
          'Savoir ce que coûte une alvéole, c’est savoir à quel prix la ' +
          'vendre. Le coût par alvéole et la marge nette se lisent en moins ' +
          'de trois clics.',
      },
    ],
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
          'Chaque organisation ne voit que ses propres fermes. L’équipe ' +
          'Wousson n’a pas accès à vos collectes, à vos ventes ni à vos ' +
          'marges.',
      },
      {
        title: 'Des chiffres recalculés, jamais retapés',
        body:
          'L’effectif, le taux de ponte, le coût par alvéole et la marge se ' +
          'recalculent à partir de ce que votre équipe a saisi. Personne ne ' +
          'les modifie à la main.',
      },
      {
        title: 'Pas de réseau, pas de faux enregistrement',
        body:
          'Sans connexion, l’application l’affiche clairement et ' +
          'n’enregistre rien. Vous savez toujours ce qui est enregistré.',
      },
      {
        title: 'Vos données restent consultables',
        body:
          'Si l’abonnement s’arrête, seule la saisie s’arrête. Tout ce que ' +
          'vous avez enregistré reste lisible.',
      },
      {
        title: 'Une personne vous répond',
        body:
          'Une question, un blocage : vous écrivez sur WhatsApp, et c’est ' +
          'quelqu’un de l’équipe qui vous répond.',
      },
    ],
    contactTitle: 'Nous contacter',
    whatsappTitle: 'WhatsApp',
    whatsappBody:
      'Le moyen le plus rapide. C’est aussi ici que se traitent les ' +
      'questions d’abonnement et de règlement.',
    emailTitle: 'Courriel',
    emailBody: 'Pour une demande écrite ou un document à nous transmettre.',
    usersTitle: 'Vous utilisez déjà Wousson',
    usersBody:
      'Le centre d’aide répond aux situations qui reviennent : une saisie ' +
      'refusée, un écran vide, un montant qui ne correspond pas.',
    ctaTitle: 'Essayez Wousson sur votre ferme',
    ctaBody: (days) =>
      `${days} jours d’essai, sans carte bancaire. Saisissez vos premières ` +
      'collectes et lisez vos premiers indicateurs.',
    ctaPricing: 'Voir les tarifs',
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
