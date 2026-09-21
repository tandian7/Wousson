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
    title: 'Connexion et accès',
    summary: 'Se connecter, retrouver son mot de passe, comprendre un refus.',
    articles: [
      {
        slug: 'mot-de-passe-oublie',
        question: 'J’ai oublié mon mot de passe',
        answer: [
          'Depuis l’écran de connexion, demandez la réinitialisation. Un ' +
            'lien vous est envoyé à votre adresse de connexion ; il ouvre ' +
            'directement l’écran de choix d’un nouveau mot de passe.',
          'Le mot de passe actuel ne vous est pas demandé : c’est justement ' +
            'celui que vous avez oublié.',
        ],
      },
      {
        slug: 'aucune-donnee',
        question: 'Je me connecte, mais je ne vois aucune donnée',
        answer: [
          'Le plus souvent, le compte n’est rattaché à aucune ferme. Un ' +
            'gestionnaire travaille DANS une ferme : son périmètre est ' +
            'cette ferme, et sans rattachement le serveur ne lui accorde ' +
            'aucune ligne.',
          'Le responsable de votre organisation peut le corriger depuis ' +
            'l’écran Utilisateurs.',
        ],
      },
      {
        slug: 'compte-suspendu',
        question: 'Mon compte affiche « aucun accès »',
        answer: [
          'Votre compte existe mais a été suspendu ou désactivé. Ce n’est ' +
            'pas une suppression : votre historique de saisies reste ' +
            'attribuable, et une réactivation vous rend vos accès intacts.',
          'Contactez le responsable de votre organisation.',
        ],
      },
    ],
  },
  {
    slug: 'compte',
    title: 'Gestion du compte',
    summary: 'Nom, téléphone, adresse de connexion, mot de passe.',
    articles: [
      {
        slug: 'changer-adresse',
        question: 'Comment changer mon adresse de connexion',
        answer: [
          'Paramètres, rubrique Sécurité. Votre mot de passe actuel est ' +
            'demandé : sans cela, un téléphone déverrouillé posé sur une ' +
            'table suffirait à prendre le compte.',
          'Le changement n’est pas immédiat. Un message de confirmation ' +
            'part vers la NOUVELLE adresse ; tant qu’il n’est pas ouvert, ' +
            'la connexion se fait toujours avec l’ancienne.',
          'Le lien reçu ne vous connecte pas : il ne fait que valider le ' +
            'changement. Vos données, votre rôle et vos accès restent les ' +
            'mêmes ; seule l’adresse de connexion change.',
        ],
      },
      {
        slug: 'modifier-profil',
        question: 'Comment modifier mon nom ou mon téléphone',
        answer: [
          'Paramètres, rubrique Profil. Ce nom identifie ' +
            'vos saisies auprès des autres membres de votre organisation.',
        ],
      },
    ],
  },
  {
    slug: 'organisation',
    title: 'Organisation et fermes',
    summary: 'Ouvrir une ferme, la fermer, changer son nom.',
    articles: [
      {
        slug: 'ouvrir-ferme',
        question: 'Comment ouvrir une nouvelle ferme',
        answer: [
          'L’ouverture d’une ferme se fait avec Wousson. C’est un acte de ' +
            'structure : il engage votre organisation, et une ferme sans ' +
            'cheptel fausse les moyennes tant qu’aucun arrivage n’y est ' +
            'enregistré.',
        ],
      },
      {
        slug: 'fermer-ferme',
        question: 'Peut-on supprimer une ferme',
        answer: [
          'Non, et c’est volontaire. Une ferme porte des collectes, des ' +
            'mortalités et des ventes : des années de saisies. La ' +
            'supprimer les emporterait.',
          'Une ferme se FERME. Elle quitte le travail quotidien et garde ' +
            'son histoire lisible. Elle peut être rouverte.',
        ],
      },
    ],
  },
  {
    slug: 'cheptel',
    title: 'Cheptel et mortalité',
    summary: 'Effectif, arrivages, transferts, déclarations de mortalité.',
    articles: [
      {
        slug: 'effectif-faux',
        question: 'L’effectif affiché ne correspond pas à mon comptage',
        answer: [
          'L’effectif n’est pas un nombre saisi : il se recalcule depuis les ' +
            'événements, soit effectif initial plus arrivages moins ' +
            'mortalités moins réformes.',
          'Un écart signifie donc qu’un événement manque ou qu’un événement ' +
            'est en trop. Parcourez les mouvements d’entrée et de sortie de ' +
            'l’onglet Effectif pour trouver lequel.',
        ],
      },
      {
        slug: 'mortalite-refusee',
        question: 'Ma déclaration de mortalité est refusée',
        answer: [
          'On ne peut pas déclarer plus de poules mortes qu’il n’y en a de ' +
            'présentes. Si le compte bloque, c’est que l’effectif ' +
            'enregistré est plus bas que ce que vous comptez : un arrivage ' +
            'manque peut-être.',
        ],
      },
    ],
  },
  {
    slug: 'collecte',
    title: 'Collecte et production',
    summary: 'Saisie quotidienne, rattrapage, corrections.',
    articles: [
      {
        slug: 'deuxieme-collecte',
        question: 'On me refuse une deuxième collecte aujourd’hui',
        answer: [
          'Il n’y a qu’une collecte par ferme et par jour. Si la journée ' +
            'est déjà enregistrée, quelqu’un a compté avant vous.',
          'Ce n’est pas un refus de droits : la journée existe déjà. ' +
            'Corrigez-la depuis Historique plutôt que d’en créer une ' +
            'seconde.',
        ],
      },
      {
        slug: 'journee-oubliee',
        question: 'J’ai oublié de saisir hier',
        answer: [
          'Le sélecteur de date remonte trois mois par ' +
            'défaut. Une journée manquée reste rattrapable.',
          'La fenêtre est large parce qu’elle sert à deux choses : ' +
            'rattraper un oubli, et reprendre l’historique d’une ferme qui ' +
            'arrive sur Wousson avec des mois de cahier.',
          'Elle se règle par organisation, entre une semaine et dix ans, ' +
            'et vaut pour toute saisie datée. ' +
            'Si la vôtre ne remonte pas assez loin, demandez-le à Wousson.',
        ],
      },
      {
        slug: 'qui-corrige',
        question: 'Qui peut corriger une collecte',
        answer: [
          'Un gestionnaire de la ferme. Le responsable lit la collecte, il ' +
            'ne peut pas réécrire ses chiffres.',
          'Chaque collecte garde le nom de celui qui l’a saisie : la ' +
            'question « qui a compté ces œufs » a toujours une réponse.',
        ],
      },
    ],
  },
  {
    slug: 'stocks',
    title: 'Aliment et stocks',
    summary: 'Sorties, réceptions, unités, autonomie.',
    articles: [
      {
        slug: 'unite-figee',
        question: 'Je ne peux pas changer l’unité d’une sortie',
        answer: [
          'L’unité est celle de l’article, fixée à sa création. Pouvoir ' +
            'sortir « 5 sacs » d’un stock tenu en kilos ferait baisser le ' +
            'niveau de cinq, et l’inventaire serait faux sans qu’aucun ' +
            'contrôle ne s’en aperçoive.',
          'Pour changer d’unité, il faut changer l’article.',
        ],
      },
      {
        slug: 'corriger-mouvement',
        question: 'Comment corriger un mouvement de stock',
        answer: [
          'Un mouvement ne se modifie pas : il se contre-passe par un ' +
            'mouvement inverse, et les deux traces restent.',
          'C’est ce qui permet de retrouver ce qui s’est réellement passé, ' +
            'plutôt qu’un chiffre qui a changé sans explication.',
        ],
      },
    ],
  },
  {
    slug: 'finances',
    title: 'Ventes, dépenses et finances',
    summary: 'Montants, créances, marges, devises.',
    articles: [
      {
        slug: 'montant-different',
        question: 'Le total enregistré diffère de ce que j’ai tapé',
        answer: [
          'Le total d’une vente est recalculé par le serveur : quantité ' +
            'multipliée par prix unitaire, avec un prix arrondi au centième.',
          '« 100 000 pour 3 sacs » donne 33 333,33 l’unité, donc 99 999,99 ' +
            'au total. L’écart est affiché sous le champ quand il existe.',
        ],
      },
      {
        slug: 'depense-figee',
        question: 'Je ne peux plus modifier une dépense',
        answer: [
          'Une dépense confirmée est figée. Sans cela, une marge déjà lue ' +
            'pourrait changer après coup.',
          'Un brouillon, lui, se reprend librement.',
        ],
      },
      {
        slug: 'deux-devises',
        question: 'Pourquoi mes montants ne sont pas additionnés',
        answer: [
          'Deux devises ne s’additionnent pas. Un total mélangeant francs ' +
            'guinéens et euros aurait l’air juste et serait faux, sans que ' +
            'rien ne le signale.',
          'Chaque devise a donc son bloc et son total.',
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
        question: 'Le bouton refuse d’imprimer ma facture',
        answer: [
          'Il nomme ce qui manque à l’en-tête : raison sociale, NIF, RCCM ' +
            'ou adresse. Sans ces mentions, la pièce aurait l’air ' +
            'officielle sans l’être.',
          'Ces informations sont saisies par Wousson et non dans ' +
            'l’application : elles engagent toutes les pièces déjà ' +
            'remises, et un NIF corrigé après coup contredirait celles qui ' +
            'sont sorties avant.',
        ],
      },
      {
        slug: 'numero-piece',
        question: 'Puis-je choisir le numéro d’une pièce',
        answer: [
          'Non. Le numéro vient du serveur, à la confirmation, et ne change ' +
            'plus ensuite. Une écriture qui porterait son propre numéro est ' +
            'refusée.',
          'La suite est propre à votre organisation et à la nature de la ' +
            'pièce ; elle repart au 1er janvier.',
        ],
      },
      {
        slug: 'piece-introuvable',
        question: 'Je ne vois pas le bouton d’impression',
        answer: [
          'L’émission est réservée au gestionnaire. Le responsable lit les ' +
            'écritures, il n’en émet pas les pièces.',
          'Sur une vente, vérifiez aussi qu’elle est confirmée : un ' +
            'brouillon n’a pas de pièce.',
        ],
      },
    ],
  },
  {
    slug: 'utilisateurs',
    title: 'Utilisateurs et permissions',
    summary: 'Inviter, rattacher, changer un rôle, désactiver.',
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
          'Un quota de courriels peut être atteint temporairement ; le lien ' +
            'fonctionne dans tous les cas.',
        ],
      },
      {
        slug: 'retirer-membre',
        question: 'Comment retirer quelqu’un de mon équipe',
        answer: [
          'On désactive un membre, on ne le supprime pas. Ses saisies ' +
            'gardent son nom : « collecte créée par Mamadou » doit rester ' +
            'lisible après son départ.',
          'Un membre désactivé perd tout accès immédiatement.',
        ],
      },
    ],
  },
  {
    slug: 'abonnement',
    title: 'Abonnement et paiement',
    summary: 'Plan, période, état du paiement.',
    articles: [
      {
        slug: 'etat-abonnement',
        question: 'Où voir l’état de mon abonnement',
        answer: [
          'Paramètres, rubrique Facturation : le plan, la période en cours ' +
            'et l’état du compte y sont lisibles.',
          'L’encaissement en ligne n’est pas encore en service : le ' +
            'règlement se fait aujourd’hui directement avec Wousson, qui ' +
            'enregistre le paiement et prolonge la période.',
        ],
      },
      {
        slug: 'saisie-suspendue',
        question: 'On me dit que la saisie est suspendue',
        answer: [
          'L’abonnement de votre organisation est échu. La lecture n’est ' +
            'jamais coupée : vos chiffres restent consultables, seule ' +
            'l’écriture est suspendue.',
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
          'L’application lit le serveur à chaque fois et ne garde aucune ' +
            'copie sur l’appareil. Sans réseau, elle le dit plutôt que de ' +
            'montrer des chiffres d’avant-hier.',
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

export function findHelpCategory(slug: string): HelpCategory | undefined {
  return HELP_CATEGORIES.find((category) => category.slug === slug);
}
