/**
 * Centre d’aide : « j’ai un problème, comment le résoudre ».
 *
 * À NE PAS CONFONDRE AVEC LE GUIDE, qui répond à « comment utiliser
 * Wousson ». Mélangées, les deux donnent un endroit où l’on ne trouve ni
 * l’un ni l’autre : celui qui cherche comment saisir une vente tombe sur
 * une FAQ, celui dont l’écran refuse quelque chose tombe sur un tutoriel.
 *
 * ARCHITECTURE VOLONTAIREMENT SIMPLE. Des données typées, versionnées avec
 * le code. Ajouter un article, c’est ajouter un objet ; ajouter une
 * catégorie, c’est ajouter une entrée. Aucun CMS n’est nécessaire tant que
 * le contenu tient dans le dépôt, et le jour où il n’y tiendra plus, ces
 * mêmes types se remplissent depuis une source distante sans qu’aucune page
 * change.
 */

export type HelpArticle = {
  readonly slug: string;
  readonly question: string;
  /** La réponse, en paragraphes. Des faits vérifiables, pas des promesses. */
  readonly answer: readonly string[];
};

export type HelpCategory = {
  readonly slug: string;
  readonly title: string;
  readonly summary: string;
  readonly articles: readonly HelpArticle[];
};

export const HELP_CATEGORIES: readonly HelpCategory[] = [
  {
    slug: 'connexion',
    title: 'Connexion et compte',
    summary:
      'Créer son compte, se connecter, retrouver son mot de passe, modifier ' +
      'son profil.',
    articles: [
      {
        slug: 'creer-un-compte',
        question: 'Je n’ai pas encore de compte',
        answer: [
          'Depuis le site, « Essayer Wousson » : vous créez vous-même votre ' +
            'compte et votre organisation, avec quatorze jours d’essai sans ' +
            'carte bancaire.',
          'Si votre responsable vous a invité, ouvrez plutôt le lien de ' +
            'l’invitation : il vous rattache à son organisation.',
        ],
      },
      {
        slug: 'mot-de-passe-oublie',
        question: 'J’ai oublié mon mot de passe',
        answer: [
          'Depuis l’écran de connexion, demandez la réinitialisation. Un ' +
            'lien part vers votre adresse de connexion ; il ouvre une page ' +
            'où choisir un nouveau mot de passe.',
          'Le lien ne vous connecte pas : revenez à l’écran de connexion et ' +
            'entrez le nouveau mot de passe.',
        ],
      },
      {
        slug: 'aucune-donnee',
        question: 'Je me connecte, mais je ne vois aucune donnée',
        answer: [
          'Le plus souvent, le compte n’est rattaché à aucune ferme. Un ' +
            'gestionnaire ne voit que les données de sa ferme.',
          'Le responsable de votre organisation peut le corriger depuis ' +
            'l’écran Utilisateurs.',
        ],
      },
      {
        slug: 'compte-suspendu',
        question: 'Mon compte affiche « aucun accès »',
        answer: [
          'Votre compte existe mais a été suspendu ou désactivé. Votre ' +
            'historique de saisies est conservé, et une réactivation vous ' +
            'rend vos accès.',
          'Contactez le responsable de votre organisation.',
        ],
      },
      {
        slug: 'changer-adresse',
        question: 'Comment changer mon adresse de connexion',
        answer: [
          'Paramètres, rubrique Sécurité. Votre mot de passe actuel est ' +
            'demandé.',
          'Le changement n’est pas immédiat. Un message de confirmation ' +
            'part vers la NOUVELLE adresse ; tant qu’il n’est pas ouvert, ' +
            'la connexion se fait toujours avec l’ancienne.',
          'Le lien reçu ne vous connecte pas : il ne fait que valider le ' +
            'changement. Vos données, votre rôle et vos accès restent les ' +
            'mêmes.',
        ],
      },
      {
        slug: 'modifier-profil',
        question: 'Comment modifier mon nom ou mon téléphone',
        answer: [
          'Paramètres, rubrique Mon profil. Ce nom identifie vos saisies ' +
            'auprès des autres membres de votre organisation.',
        ],
      },
    ],
  },
  {
    slug: 'organisation',
    title: 'Organisation et fermes',
    summary: 'Ouvrir une ferme, la renommer, la fermer.',
    articles: [
      {
        slug: 'ouvrir-ferme',
        question: 'Comment ouvrir une nouvelle ferme',
        answer: [
          'Le responsable l’ouvre depuis l’écran Fermes, avec « Ajouter une ' +
            'ferme » : un nom suffit. L’application ouvre ensuite le ' +
            'Cheptel, pour enregistrer son effectif de départ.',
        ],
      },
      {
        slug: 'renommer-ferme',
        question: 'Comment renommer une ferme ou changer son adresse',
        answer: ['Le responsable le fait depuis l’écran Fermes.'],
      },
      {
        slug: 'fermer-ferme',
        question: 'Peut-on supprimer une ferme',
        answer: [
          'Non. Une ferme conserve ses collectes, ses mortalités et ses ' +
            'ventes.',
          'Une ferme se FERME. Elle quitte le travail quotidien et garde ' +
            'son histoire lisible. Elle peut être rouverte.',
        ],
      },
    ],
  },
  {
    slug: 'cheptel',
    title: 'Cheptel et mortalité',
    summary: 'Effectif, poussins et pondeuses, mortalités.',
    articles: [
      {
        slug: 'effectif-faux',
        question: 'L’effectif affiché ne correspond pas à mon comptage',
        answer: [
          'L’effectif n’est pas un nombre saisi : il se refait depuis les ' +
            'mouvements enregistrés, séparément pour les poussins et pour ' +
            'les pondeuses.',
          'Un écart signifie qu’un événement manque, qu’un événement est en ' +
            'trop, ou qu’une mise en ponte n’a pas été enregistrée. ' +
            'Parcourez les mouvements d’entrée et de sortie de l’onglet ' +
            'Cheptel pour trouver lequel.',
        ],
      },
      {
        slug: 'mortalite-refusee',
        question: 'Ma déclaration de mortalité est refusée',
        answer: [
          'On ne peut pas déclarer plus de bêtes mortes qu’il n’y en a de ' +
            'présentes dans la catégorie choisie.',
          'Vérifiez d’abord la catégorie, poussins ou pondeuses. Si elle est ' +
            'juste, un arrivage ou une mise en ponte manque peut-être.',
        ],
      },
      {
        slug: 'effacer-mortalite',
        question: 'J’ai déclaré une mortalité par erreur',
        answer: [
          'Elle s’efface depuis l’écran Mortalités, tant que son mois est ' +
            'ouvert : par qui porte le bloc Collecte et cheptel, ou par le ' +
            'responsable.',
          'L’effacement reste tracé : ce qui a été effacé, par qui et quand.',
        ],
      },
    ],
  },
  {
    slug: 'collecte',
    title: 'Collecte et ponte',
    summary: 'Saisie quotidienne, rattrapage, corrections.',
    articles: [
      {
        slug: 'deuxieme-collecte',
        question: 'On me refuse une deuxième collecte aujourd’hui',
        answer: [
          'Il n’y a qu’une collecte par ferme et par jour. Si la journée ' +
            'est déjà enregistrée, quelqu’un a compté avant vous.',
          'Corrigez-la depuis Historique.',
        ],
      },
      {
        slug: 'journee-oubliee',
        question: 'J’ai oublié de saisir hier',
        answer: [
          'Dans la saisie, « Changer » puis la date d’hier : une journée ' +
            'manquée reste rattrapable, quelle que soit sa date.',
          'Seules deux dates sont refusées : une date future, et une date ' +
            'dans un mois déjà clôturé.',
        ],
      },
      {
        slug: 'qui-corrige',
        question: 'Qui peut corriger ou effacer une collecte',
        answer: [
          'Celui qui porte le bloc Collecte et cheptel la corrige ou ' +
            'l’efface, tant que son mois est ouvert. Le responsable peut ' +
            'l’effacer même sans ce bloc.',
          'Chaque collecte garde le nom de celui qui l’a saisie, et un ' +
            'effacement reste tracé.',
        ],
      },
    ],
  },
  {
    slug: 'stocks',
    title: 'Aliment et stocks',
    summary: 'Sorties, livraisons, unités, seuils d’alerte.',
    articles: [
      {
        slug: 'unite-figee',
        question: 'Je ne peux pas changer l’unité d’une sortie',
        answer: [
          'L’unité est celle de l’article, fixée à sa création.',
          'Pour changer d’unité, il faut changer l’article.',
        ],
      },
      {
        slug: 'corriger-mouvement',
        question: 'Comment corriger un mouvement de stock',
        answer: [
          'Un mouvement ne se modifie pas : enregistrez une correction, en ' +
            'hausse ou en baisse. Les deux traces restent.',
        ],
      },
      {
        slug: 'seuil-alerte',
        question: 'Comment être prévenu avant une rupture',
        answer: [
          'Donnez un seuil d’alerte à l’article, onglet Stocks. Sous ce ' +
            'seuil, une alerte vous prévient.',
        ],
      },
    ],
  },
  {
    slug: 'finances',
    title: 'Ventes, dépenses et finances',
    summary: 'Montants, modifications, clôture, devise.',
    articles: [
      {
        slug: 'montant-different',
        question: 'Le total enregistré diffère de ce que j’ai tapé',
        answer: [
          'Le total d’une vente est recalculé depuis la quantité et le prix ' +
            'unitaire. Quand il s’écarte de ce que vous avez tapé, l’écart ' +
            'est affiché sous le champ, avant l’enregistrement.',
        ],
      },
      {
        slug: 'depense-figee',
        question: 'Je ne peux plus modifier une vente ou une dépense',
        answer: [
          'Son mois est clôturé : plus rien n’y change, et un mois clôturé ' +
            'ne se rouvre pas.',
          'Tant que le mois est ouvert, une écriture, même confirmée, se ' +
            'modifie ou s’annule par qui porte le bloc correspondant.',
        ],
      },
      {
        slug: 'changer-de-devise',
        question: 'Comment changer de devise',
        answer: [
          'Le responsable la choisit dans Paramètres, rubrique Exploitation, ' +
            'tant qu’aucun montant n’est enregistré.',
          'Ensuite, elle ne change plus. Écrivez-nous si vous devez en ' +
            'changer.',
        ],
      },
    ],
  },
  {
    slug: 'pieces',
    title: 'Factures, reçus et bons',
    summary: 'Émission, numérotation, mentions légales.',
    articles: [
      {
        slug: 'piece-refusee',
        question: 'Ma facture porte « Xxxxx »',
        answer: [
          'Il manque une mention à l’en-tête : raison sociale, NIF, RCCM ou ' +
            'adresse. La pièce sort quand même, marquée « Mentions légales ' +
            'incomplètes ».',
          'Le responsable les complète dans Paramètres, rubrique ' +
            'Entreprise. La pièce suivante les porte.',
        ],
      },
      {
        slug: 'numero-piece',
        question: 'Puis-je choisir le numéro d’une pièce',
        answer: [
          'Non. Le numéro est attribué automatiquement à la confirmation, ' +
            'et ne change plus ensuite.',
          'La suite est propre à votre organisation et à la nature de la ' +
            'pièce ; elle repart au 1er janvier.',
        ],
      },
      {
        slug: 'piece-introuvable',
        question: 'Je ne vois pas le bouton d’impression',
        answer: [
          'Émettre une facture ou un reçu demande le bloc Ventes et ' +
            'encaissements ; un bon d’entrée ou de sortie, le bloc Aliment ' +
            'et stocks.',
          'Sur une vente, vérifiez aussi qu’elle est confirmée : un ' +
            'brouillon n’a pas de pièce.',
        ],
      },
    ],
  },
  {
    slug: 'utilisateurs',
    title: 'Utilisateurs et permissions',
    summary: 'Inviter, attribuer des gestes, désactiver.',
    articles: [
      {
        slug: 'invitation-refusee',
        question: 'Mon invitation est refusée',
        answer: [
          'Un gestionnaire doit être rattaché à une ferme ; un responsable ' +
            'ne doit pas l’être.',
          'Une adresse déjà membre de votre organisation ne peut pas être ' +
            'invitée une seconde fois.',
        ],
      },
      {
        slug: 'courriel-non-recu',
        question: 'L’invité n’a pas reçu le courriel',
        answer: [
          'L’invitation existe même quand le courriel ne part pas. Le lien ' +
            'reste affiché après l’envoi : copiez-le et transmettez-le par ' +
            'le moyen que vous voulez.',
        ],
      },
      {
        slug: 'membre-sans-saisie',
        question: 'Un membre ne peut rien saisir',
        answer: [
          'Il lui manque le bloc du geste : Collecte et cheptel, Aliment et ' +
            'stocks, Ventes et encaissements, ou Dépenses.',
          'Le responsable l’attribue depuis l’écran Utilisateurs. Sans ' +
            'aucun bloc, un membre lit tout et ne saisit rien.',
        ],
      },
      {
        slug: 'retirer-membre',
        question: 'Comment retirer quelqu’un de mon équipe',
        answer: [
          'On désactive un membre, on ne le supprime pas. Ses saisies ' +
            'gardent son nom.',
          'Un membre désactivé perd tout accès immédiatement.',
        ],
      },
    ],
  },
  {
    slug: 'abonnement',
    title: 'Abonnement et paiement',
    summary: 'Essai, état de l’abonnement, règlement.',
    articles: [
      {
        slug: 'etat-abonnement',
        question: 'Où voir l’état de mon abonnement',
        answer: [
          'Paramètres, rubrique Facturation : la période en cours et l’état ' +
            'du compte y sont lisibles.',
          'Le paiement se fait par carte, de façon sécurisée par Paddle, ' +
            'revendeur officiel de Wousson. L’abonnement se renouvelle ' +
            'automatiquement et se résilie à tout moment depuis l’espace ' +
            'client ; la période est prolongée dès que le paiement est ' +
            'confirmé.',
        ],
      },
      {
        slug: 'saisie-suspendue',
        question: 'On me dit que la saisie est suspendue',
        answer: [
          'L’essai ou l’abonnement de votre organisation est échu. Vos ' +
            'chiffres restent consultables ; seule la saisie est suspendue.',
          'La saisie reprend dès que la période est prolongée. Aucune ' +
            'donnée n’est perdue entre-temps.',
        ],
      },
    ],
  },
  {
    slug: 'technique',
    title: 'Problèmes techniques',
    summary: 'Réseau, écrans indisponibles, appareil perdu.',
    articles: [
      {
        slug: 'ecran-indisponible',
        question: 'Un écran affiche « indisponible »',
        answer: [
          'Sans réseau, l’application ne peut pas afficher les chiffres, et ' +
            'le dit. Rien n’est enregistré en silence.',
          'Tirez l’écran vers le bas pour réessayer.',
        ],
      },
      {
        slug: 'appareil-perdu',
        question: 'J’ai perdu mon téléphone',
        answer: [
          'Rien n’est stocké dessus. Changez votre mot de passe depuis un ' +
            'autre appareil, rubrique Sécurité.',
          'Si vous ne pouvez plus vous connecter, le responsable de votre ' +
            'organisation peut suspendre votre compte le temps de le ' +
            'retrouver.',
        ],
      },
    ],
  },
];
