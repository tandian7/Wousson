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
    readonly mockupCaption: string;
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
    readonly problemsTitle: string;
    readonly problemsLead: string;
    readonly problems: readonly Titled[];
    readonly trackTitle: string;
    readonly trackLead: string;
    readonly allFeatures: string;
    readonly appTitle: string;
    readonly appLead: string;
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
    readonly fromAppTitle: string;
    readonly fromAppLead: string;
  };
  readonly about: {
    readonly meta: Meta;
    readonly title: string;
    readonly lead: string;
    readonly whyTitle: string;
    readonly why: readonly string[];
    readonly forWhomTitle: string;
    readonly forWhomLead: string;
    readonly roles: readonly Titled[];
    readonly promiseTitle: string;
    readonly promiseLead: string;
    readonly principles: readonly Titled[];
    readonly contactTitle: string;
    readonly contactLead: string;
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
    mockupCaption: 'Écran de l’application, données d’exemple',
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
    problemsTitle: 'Ce que Wousson résout',
    problemsLead:
      'Quatre situations que connaît toute ferme de pondeuses, et dont le ' +
      'produit prend la charge.',
    // DES SITUATIONS, PAS DES ARGUMENTS. Chacune est vérifiable par un
    // exploitant : soit il la reconnaît, soit il passe son chemin.
    problems: [
      {
        title: 'Le cahier ne dit pas si la ferme gagne de l’argent',
        body:
          'On note les œufs, parfois les dépenses. Mais le coût réel d’une ' +
          'alvéole demande un calcul que personne ne refait chaque semaine.',
      },
      {
        title: 'Un effectif recopié dérive',
        body:
          'Chaque recopie d’un total est une occasion de se tromper. Six mois ' +
          'plus tard, plus personne ne sait où l’écart est apparu, ni combien ' +
          'de poules il y a vraiment.',
      },
      {
        title: 'Ce qui est dû finit par être oublié',
        body:
          'Une vente à crédit sur un marché se retient de tête. Les créances ' +
          'anciennes se perdent, et la trésorerie manque sans qu’on sache où ' +
          'elle est passée.',
      },
      {
        title: 'Qui a compté, et quand',
        body:
          'Quand plusieurs personnes saisissent, une correction efface ' +
          'parfois le travail d’un autre. Sans trace, un désaccord ne se ' +
          'tranche pas.',
      },
    ],
    trackTitle: 'Ce que vous suivez',
    trackLead:
      'Sept domaines, reliés entre eux : ce que la ferme produit se lit à ' +
      'côté de ce qu’elle coûte. En voici cinq.',
    allFeatures: 'Voir toutes les fonctionnalités',
    appTitle: 'Dans l’application',
    appLead: 'L’écran tel que votre équipe l’utilise.',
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
    lead:
      'Sept domaines, reliés entre eux : ce que la ferme produit se lit à ' +
      'côté de ce qu’elle coûte.',
    trackTitle: 'Ce que vous suivez',
    trackLead:
      'L’ordre suit la journée d’une ferme : le cheptel d’abord, ce qu’il ' +
      'produit, ce qu’il consomme, puis l’argent.',
    count: (n) => `${n} fonctionnalités`,
    doTitle: 'Ce que vous faites',
    rulesTitle: 'Les règles que Wousson applique',
    rulesLead:
      'Elles ne sont pas de simples consignes à l’écran : une saisie qui ne ' +
      'les respecte pas est refusée, avec la raison.',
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
    lead:
      'Deux documents, deux usages. Savoir lequel ouvrir fait gagner plus ' +
      'de temps que de chercher dans les deux.',
    guideDescription:
      'Comment se servir de Wousson, du premier écran au résultat. Treize ' +
      'parcours, chacun écrit pour le rôle qui l’accomplit : gestionnaire ' +
      'ou responsable.',
    guideCount: (n) => `${n} parcours`,
    helpDescription:
      'Une opération est refusée, un écran reste vide, un montant ne ' +
      'correspond pas. Des réponses courtes, classées par situation, qui ' +
      'disent aussi pourquoi le produit refuse.',
    helpCount: (n) => `${n} réponses`,
    beginnerTitle: 'Vous débutez',
    beginnerBody:
      'Commencez par le parcours « Bien démarrer », puis lisez celui de ' +
      'votre rôle. Une demi-heure suffit à couvrir la journée type d’un ' +
      'gestionnaire.',
    beginnerAction: 'Bien démarrer',
    stuckTitle: 'Quelque chose ne passe pas',
    stuckBody:
      'La plupart des refus de Wousson sont volontaires et s’expliquent : ' +
      'une collecte par jour, un effectif qui ne se saisit pas, une dépense ' +
      'confirmée qui se fige. Le centre d’aide dit lequel vous rencontrez.',
    fromAppTitle: 'Depuis l’application',
    fromAppLead:
      'Le menu de votre profil, dans Wousson, ouvre ces mêmes pages. Elles ' +
      'sont tenues à jour ici, en un seul endroit : ce que vous lisez ' +
      'depuis l’application est toujours la dernière version.',
  },

  about: {
    meta: {
      title: 'À propos',
      description:
        'Pourquoi Wousson existe, pour qui le produit est conçu, et comment ' +
        'il est construit.',
    },
    title: 'À propos de Wousson',
    lead:
      'Un logiciel de gestion pour les fermes avicoles pondeuses de Guinée ' +
      'et d’Afrique de l’Ouest.',
    whyTitle: 'Pourquoi le produit existe',
    why: [
      'Une ferme de pondeuses produit des chiffres tous les jours : des ' +
        'œufs ramassés, de l’aliment sorti, des poules perdues, des ventes ' +
        'encaissées ou notées pour plus tard. Ces chiffres existent presque ' +
        'toujours. Ce qui manque, c’est ce qu’ils disent une fois rapprochés.',
      'Le coût réel d’une alvéole demande de croiser l’aliment consommé, le ' +
        'cheptel présent et la ponte de la période. Le calcul n’est pas ' +
        'difficile, il est fastidieux, et donc il n’est pas fait. ' +
        'L’exploitant sait combien il vend, rarement combien il gagne.',
      'Wousson prend en charge ce rapprochement. La saisie reste le geste ' +
        'que l’équipe fait déjà, au moment où elle le fait. Le produit se ' +
        'charge du reste : rapporter, comparer, et dire ce que la période a ' +
        'coûté et rapporté.',
    ],
    forWhomTitle: 'Pour qui',
    forWhomLead:
      'Le produit est pensé pour une exploitation où plusieurs personnes ' +
      'travaillent, avec des responsabilités différentes.',
    roles: [
      {
        title: 'Le gestionnaire',
        body:
          'Il fait tourner une ferme : il compte les œufs et les mortalités, ' +
          'tient les stocks, les ventes et les dépenses. Ses écrans de ' +
          'saisie tiennent en quelques gestes, debout, dans un poulailler.',
      },
      {
        title: 'Le responsable',
        body:
          'Il gère l’ensemble des fermes de l’organisation, invite les ' +
          'membres et lit les indicateurs consolidés.',
      },
    ],
    promiseTitle: 'Ce que Wousson garantit',
    promiseLead:
      'Quatre engagements qui décident de ce que le logiciel garantit.',
    // Chacun correspond à une décision écrite dans `docs/architecture/` :
    // ils se vérifient à l’usage.
    principles: [
      {
        title: 'Vos données restent les vôtres',
        body:
          'Chaque organisation ne voit que ses propres fermes. Cette ' +
          'séparation ne dépend pas de l’écran affiché : aucune erreur de ' +
          'manipulation ne peut ouvrir les chiffres d’une autre exploitation.',
      },
      {
        title: 'Des chiffres qui ne dérivent pas',
        body:
          'L’effectif, le taux de ponte et les marges se recalculent à ' +
          'partir de ce que votre équipe a saisi. Un chiffre affiché est ' +
          'toujours la somme de ce qui a été enregistré, jamais une valeur ' +
          'recopiée.',
      },
      {
        title: 'Le même outil sur tous vos écrans',
        body:
          'Le téléphone, la tablette et l’ordinateur ouvrent la même ' +
          'application, avec les mêmes chiffres. Une amélioration arrive ' +
          'partout le même jour.',
      },
      {
        title: 'Le produit dit quand il ne peut pas',
        body:
          'Sans réseau, l’application l’affiche et n’enregistre rien. Elle ' +
          'ne fait jamais semblant d’avoir enregistré, parce qu’une saisie ' +
          'perdue sans le savoir coûte plus cher qu’une saisie refusée.',
      },
    ],
    contactTitle: 'Nous contacter',
    contactLead:
      'Selon ce que vous cherchez, la bonne porte n’est pas la même.',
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
    lead:
      'Treize parcours, chacun mené du premier écran au résultat. Ils ' +
      'décrivent le produit tel qu’il fonctionne, pas tel qu’il devrait ' +
      'fonctionner.',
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
    lead: (n) =>
      `${n} réponses, classées par situation. Chacune décrit ce que le ` +
      'produit fait réellement, y compris quand il refuse une opération.',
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
