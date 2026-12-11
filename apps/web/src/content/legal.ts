/**
 * Les documents juridiques du produit.
 *
 * Les quatre premiers sont FOURNIS PAR L’ÉDITEUR, pas rédigés ici. Ce
 * fichier les met en forme et ne les invente pas : ce qui n’a pas été
 * communiqué reste marqué comme tel, avec `null`.
 *
 * UNE PAGE CHACUN. Empilés sur une seule page, ils obligeaient à faire
 * défiler des conditions générales entières pour atteindre les cookies, et
 * un lien vers la confidentialité tombait au milieu d’un texte commencé
 * plus haut. Chaque `slug` est donc un segment d’URL, pas une ancre.
 *
 * Les renommer casse le pied de page et l’application Flutter ;
 * `apps/app/test/core/links/public_site_parity_test.dart` le signale.
 */

export type LegalItem = {
  readonly term: string;
  /** `null` tant que le fait n’a pas été fourni par l’éditeur. */
  readonly value: string | null;
};

export type LegalBlock =
  | { readonly kind: 'text'; readonly text: string }
  | { readonly kind: 'list'; readonly items: readonly string[] }
  | { readonly kind: 'facts'; readonly items: readonly LegalItem[] }
  /**
   * Une phrase suivie d’un lien. `href` commence par `/` pour une page
   * du site (la langue s’y ajoute), par `https://` pour un site tiers.
   */
  | {
      readonly kind: 'link';
      readonly text: string;
      readonly label: string;
      readonly href: string;
    };

export type LegalArticle = {
  readonly title: string;
  readonly blocks: readonly LegalBlock[];
};

export type LegalDocument = {
  readonly slug: string;
  readonly title: string;
  readonly intro: string;
  /** ISO 8601. La page la met dans sa langue. */
  readonly updated: string;
  readonly articles: readonly LegalArticle[];
};

const UPDATED = '2026-08-31';
/** Date des textes revus pour le paiement par Paddle (ADR-054). */
export const UPDATED_BILLING = '2026-12-10';
/** Date de la politique de confidentialité revue pour les vocaux (ADR-056). */
export const UPDATED_PRIVACY = '2026-12-11';
const CONTACT = 'contact@wousson.com';
/** Téléphone et WhatsApp de l’éditeur, tel qu’il se lit. */
export const PHONE_DISPLAY = '+33 7 53 03 94 97';
/** Conditions d’achat de Paddle, revendeur des abonnements. */
export const PADDLE_BUYER_TERMS =
  'https://www.paddle.com/legal/checkout-buyer-terms';
export const REFUND_PATH = '/informations-legales/remboursement';

export const LEGAL_DOCUMENTS: readonly LegalDocument[] = [
  // -------------------------------------------------------------------
  {
    slug: 'mentions-legales',
    title: 'Mentions légales',
    updated: UPDATED_BILLING,
    intro:
      'Cette page identifie l’éditeur du site Wousson et présente les ' +
      'principales informations relatives au service.',
    articles: [
      {
        title: 'Éditeur du site',
        blocks: [
          {
            kind: 'facts',
            items: [
              { term: 'Dénomination', value: 'Badiar Tech' },
              { term: 'Siège', value: 'Koundara, République de Guinée' },
              { term: 'Adresse électronique', value: CONTACT },
              { term: 'Téléphone et WhatsApp', value: PHONE_DISPLAY },
            ],
          },
          {
            kind: 'text',
            text:
              'Badiar Tech est une structure privée établie en République ' +
              'de Guinée et éditrice de Wousson, une solution SaaS destinée ' +
              'à la gestion des fermes avicoles.',
          },
        ],
      },
      {
        title: 'Hébergement',
        blocks: [
          {
            kind: 'text',
            text:
              'Le site public et l’application sont hébergés par Cloudflare ' +
              'Pages, service de Cloudflare, Inc., 101 Townsend Street, San ' +
              'Francisco, CA 94107, États-Unis.',
          },
          {
            kind: 'text',
            text:
              'L’application Wousson et ses données utilisent notamment ' +
              'Supabase pour la base de données, l’authentification, le ' +
              'stockage et les services nécessaires au fonctionnement de la ' +
              'plateforme.',
          },
          {
            kind: 'text',
            text:
              'Les informations relatives aux régions et coordonnées ' +
              'précises des infrastructures d’hébergement pourront être ' +
              'complétées ultérieurement.',
          },
        ],
      },
      {
        title: 'Propriété intellectuelle',
        blocks: [
          {
            kind: 'text',
            text:
              'Les textes, la charte graphique, le logo, le nom Wousson, ' +
              'les interfaces, le logiciel et les éléments d’identité ' +
              'visuelle présents sur ce site et dans l’application ' +
              'appartiennent à Badiar Tech ou sont utilisés avec ' +
              'l’autorisation de leurs titulaires.',
          },
          {
            kind: 'text',
            text:
              'Toute reproduction ou exploitation, totale ou partielle, ' +
              'sans autorisation préalable, est interdite.',
          },
        ],
      },
      {
        title: 'Services tiers',
        blocks: [
          {
            kind: 'text',
            text:
              'Wousson utilise certains services fournis par des ' +
              'prestataires tiers pour assurer son fonctionnement, ' +
              'notamment l’hébergement, l’authentification, le stockage, la ' +
              'base de données et l’envoi de communications électroniques.',
          },
          {
            kind: 'text',
            text:
              'L’utilisation de ces services ne constitue pas une ' +
              'affiliation avec Badiar Tech au-delà de leur rôle technique.',
          },
        ],
      },
      {
        title: 'Données personnelles',
        blocks: [
          {
            kind: 'text',
            text:
              'Le traitement des données personnelles utilisées dans ' +
              'Wousson est décrit dans notre politique de confidentialité.',
          },
          {
            kind: 'text',
            text:
              'Les règles applicables à l’utilisation du service sont ' +
              'précisées dans nos conditions générales d’utilisation.',
          },
        ],
      },
      {
        title: 'Contact',
        blocks: [
          {
            kind: 'text',
            text:
              'Pour toute question concernant Wousson ou Badiar Tech : ' +
              `${CONTACT}, ou ${PHONE_DISPLAY} par téléphone ou WhatsApp.`,
          },
        ],
      },
    ],
  },

  // -------------------------------------------------------------------
  {
    slug: 'confidentialite',
    title: 'Politique de confidentialité',
    updated: UPDATED_PRIVACY,
    intro:
      'Wousson collecte uniquement les informations nécessaires à la ' +
      'création des comptes, au fonctionnement du service et à la gestion ' +
      'des fermes. Cette page explique quelles informations sont ' +
      'collectées, pourquoi elles le sont et comment elles sont protégées.',
    articles: [
      {
        title: 'Responsable du traitement',
        blocks: [
          {
            kind: 'text',
            text:
              'Le responsable du traitement des données est Badiar Tech, ' +
              'dont le siège est situé à Koundara, République de Guinée.',
          },
          {
            kind: 'text',
            text:
              'Contact pour toute question relative à vos données : ' +
              `${CONTACT}`,
          },
        ],
      },
      {
        title: 'Données que nous collectons',
        blocks: [
          {
            kind: 'text',
            text: 'Selon votre utilisation de Wousson, nous pouvons collecter :',
          },
          {
            kind: 'list',
            items: [
              'Nom et prénom',
              'Adresse électronique',
              'Numéro de téléphone lorsqu’il est renseigné',
              'Informations relatives à votre organisation',
              'Informations relatives à vos fermes',
              'Données saisies dans le cadre de l’activité de la ferme',
              'Historique des actions effectuées dans le service',
              'Informations techniques nécessaires au fonctionnement et à ' +
                'la sécurité du service',
            ],
          },
          {
            kind: 'text',
            text:
              'Les données d’activité peuvent notamment concerner le ' +
              "cheptel, les mortalités, la production d'œufs, l’aliment, " +
              'les ventes et les dépenses.',
          },
          {
            kind: 'text',
            text:
              'Nous ne vous demandons pas de données qui ne sont pas ' +
              'nécessaires au fonctionnement de Wousson.',
          },
        ],
      },
      {
        title: 'Pourquoi nous utilisons vos données',
        blocks: [
          {
            kind: 'text',
            text: 'Chaque donnée collectée répond à une finalité précise :',
          },
          {
            kind: 'list',
            items: [
              'Gérer votre compte : créer votre compte et vous permettre ' +
                'd’accéder à Wousson.',
              'Gérer votre organisation et vos fermes : permettre aux ' +
                'utilisateurs autorisés d’accéder aux données de leur ' +
                'organisation.',
              'Fournir le service : enregistrer les données saisies et ' +
                'calculer les indicateurs de gestion.',
              'Assurer la traçabilité : conserver l’historique des actions ' +
                'effectuées dans l’application.',
              'Assurer la sécurité : protéger les comptes et les données ' +
                'contre les accès non autorisés.',
              'Vous contacter : répondre à vos demandes et vous transmettre ' +
                'les informations nécessaires au fonctionnement du service.',
            ],
          },
          {
            kind: 'text',
            text:
              'Vos données ne sont pas vendues ni louées à des tiers à des ' +
              'fins commerciales.',
          },
        ],
      },
      {
        title: 'Séparation des données',
        blocks: [
          { kind: 'text', text: 'Wousson est un service multi-tenant.' },
          {
            kind: 'text',
            text:
              'Les données d’une organisation sont séparées de celles des ' +
              'autres organisations. L’accès aux données est contrôlé au ' +
              'niveau de la base de données et non uniquement au niveau de ' +
              'l’interface.',
          },
          {
            kind: 'text',
            text:
              'L’équipe Badiar Tech n’a pas d’accès direct aux données ' +
              'd’exploitation des clients dans le fonctionnement normal du ' +
              'service.',
          },
        ],
      },
      {
        title: 'Traçabilité',
        blocks: [
          {
            kind: 'text',
            text:
              'Wousson conserve certaines informations relatives aux ' +
              'actions effectuées par les utilisateurs afin de permettre la ' +
              'traçabilité de l’activité.',
          },
          {
            kind: 'text',
            text:
              'Par exemple, lorsqu’une collecte est saisie par un ' +
              'utilisateur, cette action peut rester associée à son ' +
              'identité même après son départ de l’organisation.',
          },
          {
            kind: 'text',
            text:
              'Cette conservation est nécessaire pour maintenir un ' +
              'historique fiable des opérations effectuées dans une ferme.',
          },
        ],
      },
      {
        title: 'Prestataires techniques',
        blocks: [
          {
            kind: 'text',
            text:
              'Wousson utilise des prestataires techniques nécessaires au ' +
              'fonctionnement du service, notamment pour :',
          },
          {
            kind: 'list',
            items: [
              'l’hébergement',
              'la base de données',
              'l’authentification',
              'le stockage',
              'l’envoi de courriels',
              'le paiement des abonnements',
              'la transcription des messages vocaux',
            ],
          },
          {
            kind: 'text',
            text:
              'Les abonnements sont payés auprès de Paddle.com, revendeur ' +
              'officiel (Merchant of Record) de Wousson. Paddle collecte et ' +
              'traite les données de facturation et de paiement : nom, ' +
              'adresse électronique, pays, adresse de facturation, numéro ' +
              'de TVA le cas échéant et moyen de paiement. Wousson ne ' +
              'reçoit ni ne stocke aucun numéro de carte bancaire. Paddle ' +
              'nous transmet uniquement ce qui sert à suivre l’abonnement : ' +
              'son état, sa formule, ses dates et ses factures.',
          },
          {
            kind: 'link',
            text: 'Paddle traite ces données selon sa propre politique :',
            label: 'politique de confidentialité de Paddle',
            href: 'https://www.paddle.com/legal/privacy',
          },
          {
            kind: 'text',
            text:
              'Ces prestataires peuvent traiter certaines données ' +
              'uniquement dans le cadre des services nécessaires au ' +
              'fonctionnement de Wousson.',
          },
        ],
      },
      {
        title: 'Échanges avec l’assistant WhatsApp',
        blocks: [
          {
            kind: 'text',
            text:
              'Lorsque vous écrivez à l’assistant WhatsApp de Wousson, vos ' +
              'messages, ses réponses et votre numéro de téléphone sont ' +
              'conservés 90 jours au plus après votre dernier message, puis ' +
              'supprimés. Si votre numéro est relié à un compte Wousson, ces ' +
              'échanges sont aussi supprimés avec le compte.',
          },
          {
            kind: 'text',
            text:
              'Lorsque vous demandez à parler à l’équipe, votre demande et ' +
              'vos derniers messages lui sont transmis par courriel, par ' +
              'l’intermédiaire de notre prestataire d’envoi de courriels, ' +
              'Brevo.',
          },
        ],
      },
      {
        title: 'Messages vocaux envoyés à l’assistant WhatsApp',
        blocks: [
          {
            kind: 'text',
            text:
              'Lorsque votre numéro est relié à un compte Wousson, vous ' +
              'pouvez dicter une saisie par message vocal. Ce message est ' +
              'transcrit en texte par un sous-traitant de transcription : ' +
              'OpenAI, avec son service Whisper, ou le cas échéant un ' +
              'fournisseur offrant un service de transcription compatible. ' +
              'Les messages vocaux d’un numéro qui n’est relié à aucun ' +
              'compte ne lui sont pas transmis.',
          },
          {
            kind: 'text',
            text:
              'Ce sous-traitant reçoit uniquement l’enregistrement de votre ' +
              'voix. Il ne reçoit ni votre numéro de téléphone, ni votre ' +
              'nom, ni aucune autre information de votre compte.',
          },
          {
            kind: 'text',
            text:
              'Wousson ne conserve pas l’enregistrement audio : il est ' +
              'traité en mémoire, le temps de la transcription, et n’est ' +
              'jamais stocké. Seule la transcription est conservée, le temps ' +
              'que vous confirmiez la saisie. Elle est effacée dès votre ' +
              'réponse. Sans réponse, elle expire au bout de 30 minutes et ' +
              'ne peut plus servir, puis elle est effacée lors du traitement ' +
              'suivant de l’assistant. Rien n’est enregistré sans votre ' +
              'confirmation par OUI.',
          },
          {
            kind: 'text',
            text:
              'Le fournisseur de transcription ne conserve pas ' +
              'l’enregistrement au-delà de ce que prévoit son contrat. Il ' +
              'peut traiter les données hors de l’Union européenne ; ce ' +
              'transfert est encadré par les garanties contractuelles ' +
              'prévues avec lui.',
          },
        ],
      },
      {
        title: 'Sécurité',
        blocks: [
          {
            kind: 'text',
            text:
              'Badiar Tech met en œuvre des mesures techniques destinées à ' +
              'protéger les données contre les accès non autorisés, la ' +
              'perte, la modification ou la divulgation.',
          },
          {
            kind: 'text',
            text:
              'Les accès sont contrôlés selon les rôles et permissions des ' +
              'utilisateurs.',
          },
        ],
      },
      {
        title: 'Conservation',
        blocks: [
          {
            kind: 'text',
            text:
              'Les données sont conservées pendant la durée nécessaire au ' +
              'fonctionnement du service et à la gestion de l’organisation.',
          },
          {
            kind: 'text',
            text:
              'Certaines données d’historique peuvent être conservées plus ' +
              'longtemps lorsqu’elles sont nécessaires à la traçabilité des ' +
              'opérations effectuées dans Wousson.',
          },
        ],
      },
      {
        title: 'Vos droits',
        blocks: [
          {
            kind: 'text',
            text:
              'Vous pouvez nous contacter pour demander l’accès aux données ' +
              'personnelles vous concernant ou leur rectification lorsqu’elles ' +
              'sont incorrectes.',
          },
          {
            kind: 'text',
            text:
              'Selon les conditions prévues par la réglementation ' +
              'applicable, vous pouvez également demander la suppression de ' +
              'certaines données.',
          },
          {
            kind: 'text',
            text: `Pour exercer vos droits : ${CONTACT}`,
          },
        ],
      },
      {
        title: 'Modification de la présente politique',
        blocks: [
          {
            kind: 'text',
            text:
              'Cette politique peut évoluer en fonction de l’évolution de ' +
              'Wousson, de nos services ou de la réglementation applicable.',
          },
        ],
      },
    ],
  },

  // -------------------------------------------------------------------
  {
    slug: 'conditions-generales',
    title: 'Conditions générales d’utilisation',
    updated: UPDATED_BILLING,
    intro:
      'Ces conditions encadrent l’accès à Wousson et l’utilisation de ses ' +
      'fonctionnalités. Elles précisent également les responsabilités de ' +
      'Badiar Tech et celles des organisations et utilisateurs qui ' +
      'utilisent le service.',
    articles: [
      {
        title: 'Objet',
        blocks: [
          {
            kind: 'text',
            text:
              'Les présentes conditions générales d’utilisation définissent ' +
              'les modalités d’accès et d’utilisation de Wousson, service ' +
              'édité par Badiar Tech, dont le siège est situé à Koundara, ' +
              'République de Guinée.',
          },
          {
            kind: 'text',
            text:
              'Toute personne utilisant Wousson est désignée comme ' +
              '« utilisateur ».',
          },
        ],
      },
      {
        title: 'Acceptation',
        blocks: [
          {
            kind: 'text',
            text:
              'La création d’un compte ou l’utilisation de Wousson vaut ' +
              'acceptation des présentes conditions.',
          },
          {
            kind: 'text',
            text:
              'Si vous n’acceptez pas ces conditions, vous ne devez pas ' +
              'utiliser le service.',
          },
        ],
      },
      {
        title: 'Accès au service',
        blocks: [
          {
            kind: 'text',
            text:
              'Wousson est accessible depuis les appareils et navigateurs ' +
              'compatibles. L’utilisation du service nécessite une connexion ' +
              'Internet.',
          },
          {
            kind: 'text',
            text:
              'Les frais liés à l’accès à Internet et à l’équipement ' +
              'utilisé restent à la charge de l’utilisateur.',
          },
          {
            kind: 'text',
            text:
              'Badiar Tech peut interrompre temporairement le service pour ' +
              'maintenance, en cas de panne technique ou pour toute autre ' +
              'raison indépendante de sa volonté.',
          },
        ],
      },
      {
        title: 'Fonctionnalités',
        blocks: [
          {
            kind: 'text',
            text:
              'Wousson est une solution de gestion destinée aux exploitants ' +
              'et gestionnaires de fermes avicoles.',
          },
          {
            kind: 'text',
            text:
              'Selon son rôle et les permissions qui lui sont attribuées, ' +
              'l’utilisateur peut notamment :',
          },
          {
            kind: 'list',
            items: [
              'gérer une ou plusieurs fermes',
              'suivre le cheptel',
              "enregistrer la production d'œufs",
              'enregistrer les mortalités',
              'suivre l’aliment',
              'enregistrer les ventes',
              'enregistrer les dépenses',
              'consulter les indicateurs de gestion',
              'gérer les utilisateurs de son organisation',
            ],
          },
          {
            kind: 'text',
            text:
              'Les fonctionnalités de Wousson peuvent évoluer au cours du ' +
              'développement du service.',
          },
        ],
      },
      {
        title: 'Compte utilisateur',
        blocks: [
          {
            kind: 'text',
            text:
              'Certaines fonctionnalités nécessitent la création d’un ' +
              'compte. L’utilisateur doit fournir des informations exactes ' +
              'et les maintenir à jour.',
          },
          {
            kind: 'text',
            text:
              'Les identifiants de connexion sont personnels. ' +
              'L’utilisateur doit prendre les mesures nécessaires pour ' +
              'empêcher leur utilisation par une personne non autorisée.',
          },
        ],
      },
      {
        title: 'Organisations et permissions',
        blocks: [
          {
            kind: 'text',
            text:
              'Wousson permet à plusieurs utilisateurs d’une même ' +
              'organisation d’utiliser le service avec des permissions ' +
              'différentes.',
          },
          {
            kind: 'text',
            text:
              'L’organisation est responsable des utilisateurs auxquels ' +
              'elle donne accès et des permissions qui leur sont attribuées.',
          },
          {
            kind: 'text',
            text:
              'Un utilisateur ne doit pas tenter d’accéder aux données ' +
              'd’une organisation ou d’une ferme à laquelle il n’est pas ' +
              'autorisé à accéder.',
          },
        ],
      },
      {
        title: 'Données saisies',
        blocks: [
          {
            kind: 'text',
            text:
              'Les données relatives aux fermes sont saisies par les ' +
              'organisations et leurs utilisateurs. L’organisation reste ' +
              'responsable de l’exactitude des informations qu’elle saisit ' +
              'dans Wousson.',
          },
          {
            kind: 'text',
            text:
              'Wousson utilise ces données pour fournir ses fonctionnalités ' +
              'et calculer les indicateurs présentés dans l’application.',
          },
          {
            kind: 'text',
            text:
              'Les indicateurs fournis par Wousson constituent des outils ' +
              'd’aide à la gestion et ne remplacent pas le jugement de ' +
              'l’utilisateur.',
          },
        ],
      },
      {
        title: 'Utilisation interdite',
        blocks: [
          { kind: 'text', text: 'Il est notamment interdit de :' },
          {
            kind: 'list',
            items: [
              'utiliser Wousson pour une activité illégale',
              'tenter d’accéder aux données d’un autre utilisateur ou d’une ' +
                'autre organisation',
              'contourner les mécanismes de sécurité',
              'utiliser le compte d’un autre utilisateur sans autorisation',
              'introduire volontairement des données malveillantes',
              'perturber volontairement le fonctionnement du service',
              'copier ou reproduire le logiciel Wousson sans autorisation',
            ],
          },
        ],
      },
      {
        title: 'Paiement et facturation',
        blocks: [
          {
            kind: 'text',
            text:
              'Les commandes sont traitées par Paddle.com, revendeur ' +
              'officiel (Merchant of Record) de Wousson. Paddle encaisse le ' +
              'paiement, émet les factures, calcule et reverse la TVA, et ' +
              'traite les remboursements. Le service client lié au paiement ' +
              'relève de Paddle ; pour toute autre question, écrivez à ' +
              `${CONTACT}.`,
          },
          {
            kind: 'link',
            text: 'L’achat est également soumis aux conditions de Paddle :',
            label: 'conditions d’achat de Paddle',
            href: PADDLE_BUYER_TERMS,
          },
        ],
      },
      {
        title: 'Tarifs, essai et renouvellement',
        blocks: [
          {
            kind: 'list',
            items: [
              'Formule mensuelle : 22 € HT par mois.',
              'Formule annuelle : 220 € HT par an, soit deux mois offerts.',
              'La TVA applicable est calculée selon le pays du client au ' +
                'moment du paiement.',
              'Toute organisation qui crée son compte bénéficie de quatorze ' +
                'jours d’essai gratuit, sans carte bancaire. À la fin de ' +
                'l’essai, la saisie est suspendue tant qu’aucun abonnement ' +
                'n’est souscrit ; les données restent consultables.',
              'L’abonnement est sans engagement. Il se renouvelle ' +
                'automatiquement à la fin de chaque période, mensuelle ou ' +
                'annuelle, par prélèvement sur le moyen de paiement ' +
                'enregistré.',
              'L’abonnement se résilie à tout moment depuis l’espace client. ' +
                'La résiliation prend effet à la fin de la période en cours, ' +
                'déjà payée.',
              'En cas d’échec de paiement, l’accès complet est maintenu ' +
                'pendant sept jours ; au-delà, les données restent ' +
                'consultables mais la saisie est suspendue jusqu’au ' +
                'règlement.',
            ],
          },
          {
            kind: 'link',
            text: 'Les conditions de remboursement sont précisées dans notre',
            label: 'politique de remboursement',
            href: REFUND_PATH,
          },
        ],
      },
      {
        title: 'Disponibilité',
        blocks: [
          {
            kind: 'text',
            text:
              'Badiar Tech met en œuvre des moyens raisonnables pour ' +
              'maintenir Wousson disponible. Cependant, aucune ' +
              'disponibilité permanente ne peut être garantie.',
          },
          {
            kind: 'text',
            text:
              'Le service peut notamment être temporairement indisponible ' +
              'en raison d’une maintenance, d’une panne technique, d’une ' +
              'interruption de connexion ou d’un problème affectant un ' +
              'prestataire.',
          },
        ],
      },
      {
        title: 'Propriété intellectuelle',
        blocks: [
          {
            kind: 'text',
            text:
              'Wousson, son nom, son logo, son logiciel, son interface, sa ' +
              'documentation et ses contenus sont protégés par les règles ' +
              'applicables en matière de propriété intellectuelle. Ils ' +
              'appartiennent à Badiar Tech ou à leurs titulaires respectifs.',
          },
          {
            kind: 'text',
            text:
              'L’utilisation de Wousson ne transfère aucun droit de ' +
              'propriété intellectuelle à l’utilisateur.',
          },
        ],
      },
      {
        title: 'Responsabilité',
        blocks: [
          {
            kind: 'text',
            text:
              'Badiar Tech met en œuvre des moyens raisonnables pour ' +
              'assurer le bon fonctionnement du service.',
          },
          {
            kind: 'text',
            text:
              'L’organisation reste responsable des données qu’elle saisit ' +
              'et des décisions prises à partir des informations et ' +
              'indicateurs affichés dans Wousson. Badiar Tech ne saurait ' +
              'être tenue responsable des décisions agricoles, commerciales ' +
              'ou financières prises à partir du service.',
          },
          {
            kind: 'text',
            text:
              'Cette limitation ne s’applique pas lorsque la loi prévoit ' +
              'une responsabilité qui ne peut être exclue.',
          },
        ],
      },
      {
        title: 'Données personnelles',
        blocks: [
          {
            kind: 'text',
            text:
              'Le traitement des données personnelles utilisées dans ' +
              'Wousson est décrit dans notre politique de confidentialité, ' +
              'qui fait partie intégrante des présentes conditions.',
          },
        ],
      },
      {
        title: 'Modification des conditions',
        blocks: [
          {
            kind: 'text',
            text:
              'Badiar Tech peut modifier les présentes conditions afin de ' +
              'tenir compte de l’évolution de Wousson ou de la ' +
              'réglementation. La version publiée sur le site est la version ' +
              'en vigueur.',
          },
        ],
      },
      {
        title: 'Suspension et résiliation',
        blocks: [
          {
            kind: 'text',
            text:
              'Badiar Tech peut suspendre ou résilier un compte en cas de ' +
              'violation grave ou répétée des présentes conditions, ' +
              'd’utilisation frauduleuse du service ou de risque important ' +
              'pour la sécurité de Wousson.',
          },
          {
            kind: 'text',
            text:
              'L’organisation peut mettre fin à son utilisation du service ' +
              'selon les modalités applicables à son abonnement. Le ' +
              'traitement des données après la fin du service est soumis à ' +
              'notre politique de confidentialité.',
          },
        ],
      },
      {
        title: 'Droit applicable et litiges',
        blocks: [
          {
            kind: 'text',
            text:
              'Badiar Tech étant établie en République de Guinée, les ' +
              'présentes conditions sont soumises au droit applicable en ' +
              'République de Guinée.',
          },
          {
            kind: 'text',
            text:
              'En cas de différend, les parties chercheront en priorité une ' +
              'solution amiable. À défaut d’accord amiable, le différend ' +
              'sera soumis aux juridictions compétentes conformément au ' +
              'droit applicable.',
          },
        ],
      },
      {
        title: 'Contact',
        blocks: [
          {
            kind: 'text',
            text:
              'Pour toute question relative aux présentes conditions : ' +
              `Badiar Tech, Koundara, République de Guinée, ${CONTACT}`,
          },
        ],
      },
    ],
  },

  // -------------------------------------------------------------------
  {
    slug: 'remboursement',
    title: 'Politique de remboursement',
    updated: UPDATED_BILLING,
    intro:
      'Cette page explique quand et comment un paiement d’abonnement ' +
      'Wousson peut être remboursé.',
    articles: [
      {
        title: 'Qui rembourse',
        blocks: [
          {
            kind: 'text',
            text:
              'Les abonnements Wousson sont vendus par Paddle.com, revendeur ' +
              'officiel (Merchant of Record). Les remboursements sont ' +
              'traités par Paddle, sur le moyen de paiement utilisé lors de ' +
              'l’achat.',
          },
        ],
      },
      {
        title: 'Droit de rétractation',
        blocks: [
          {
            kind: 'text',
            text:
              'Si vous êtes un consommateur, vous disposez d’un délai de ' +
              'quatorze jours à compter de la souscription pour vous ' +
              'rétracter, sans avoir à vous justifier.',
          },
        ],
      },
      {
        title: 'Remboursement dans les quatorze jours',
        blocks: [
          {
            kind: 'text',
            text:
              'Tout client peut demander le remboursement d’un paiement ' +
              'dans les quatorze jours qui le suivent. Écrivez à ' +
              `${CONTACT} en indiquant l’organisation concernée et la date ` +
              'du paiement. Le remboursement est effectué par Paddle sur le ' +
              'moyen de paiement d’origine ; le délai d’apparition sur votre ' +
              'compte dépend de votre banque.',
          },
        ],
      },
      {
        title: 'Après quatorze jours',
        blocks: [
          {
            kind: 'text',
            text:
              'Passé ce délai, un paiement n’est plus remboursé. Vous pouvez ' +
              'résilier à tout moment depuis l’espace client : la ' +
              'résiliation prend effet à la fin de la période en cours, et ' +
              'aucun remboursement au prorata n’est accordé pour la période ' +
              'restante.',
          },
          {
            kind: 'text',
            text:
              'Après la résiliation, vos données restent consultables ; ' +
              'seule la saisie est suspendue.',
          },
        ],
      },
      {
        title: 'Contact',
        blocks: [
          {
            kind: 'text',
            text:
              `Pour toute demande de remboursement : ${CONTACT}, ou ` +
              `${PHONE_DISPLAY} par téléphone ou WhatsApp.`,
          },
          {
            kind: 'link',
            text: 'Voir aussi les',
            label: 'conditions d’achat de Paddle',
            href: PADDLE_BUYER_TERMS,
          },
        ],
      },
    ],
  },

  // -------------------------------------------------------------------
  {
    slug: 'cookies',
    title: 'Politique relative aux cookies',
    updated: UPDATED,
    intro:
      'Wousson utilise uniquement les cookies et mécanismes de stockage ' +
      'nécessaires au fonctionnement de ses services.',
    articles: [
      {
        title: 'Site public',
        blocks: [
          {
            kind: 'text',
            text:
              'Le site public de Wousson ne dépose actuellement aucun ' +
              'cookie destiné à la publicité ou à la mesure d’audience.',
          },
          {
            kind: 'text',
            text:
              'La consultation des pages publiques peut donc être effectuée ' +
              'sans accepter de cookies publicitaires ou analytiques.',
          },
        ],
      },
      {
        title: 'Application Wousson',
        blocks: [
          {
            kind: 'text',
            text:
              'L’application Wousson peut utiliser un stockage local ' +
              'strictement nécessaire au maintien de la session ' +
              'authentifiée et au bon fonctionnement de l’application.',
          },
          {
            kind: 'text',
            text:
              'Ces mécanismes ne sont pas utilisés pour suivre votre ' +
              'activité à des fins publicitaires.',
          },
        ],
      },
      {
        title: 'Services tiers',
        blocks: [
          {
            kind: 'text',
            text:
              'Certains services techniques utilisés par Wousson peuvent ' +
              'utiliser leurs propres mécanismes techniques nécessaires à ' +
              'leur fonctionnement.',
          },
          {
            kind: 'text',
            text:
              'Ces mécanismes sont soumis aux conditions et politiques de ' +
              'confidentialité des prestataires concernés.',
          },
        ],
      },
      {
        title: 'Modification',
        blocks: [
          {
            kind: 'text',
            text:
              'Cette politique peut évoluer si de nouveaux services ou ' +
              'outils nécessitant des cookies sont ajoutés à Wousson. Toute ' +
              'modification importante sera reflétée sur cette page.',
          },
        ],
      },
    ],
  },

  // -------------------------------------------------------------------
  // Décrit ce que l’application fait (ADR-026, ADR-039). Les magasins
  // d’applications exigent cette page ; elle change avec le code.
  {
    slug: 'suppression-de-compte',
    title: 'Suppression du compte et des données',
    updated: '2026-11-14',
    intro:
      'Cette page explique comment supprimer un compte Wousson ou une ' +
      'organisation entière, depuis l’application ou sans elle, et ce que ' +
      'deviennent les données.',
    articles: [
      {
        title: 'Supprimer son compte depuis l’application',
        blocks: [
          {
            kind: 'text',
            text:
              'Tout membre d’une organisation peut supprimer son propre ' +
              'compte dans l’application Wousson, éditée par Badiar Tech.',
          },
          {
            kind: 'list',
            items: [
              'Ouvrez Paramètres, puis Sécurité.',
              'Choisissez « Supprimer mon compte ».',
              'Confirmez avec votre mot de passe.',
            ],
          },
          {
            kind: 'text',
            text:
              'La suppression est immédiate et ne peut pas être annulée. ' +
              'Vous êtes déconnecté et ne pouvez plus vous connecter avec ' +
              'ce compte.',
          },
          {
            kind: 'text',
            text:
              'Le dernier responsable actif d’une organisation ne peut pas ' +
              'supprimer son seul compte : il nomme d’abord un autre ' +
              'responsable, ou demande la suppression de l’organisation.',
          },
        ],
      },
      {
        title: 'Supprimer une organisation et toutes ses données',
        blocks: [
          {
            kind: 'text',
            text:
              'Le responsable d’une organisation peut demander la ' +
              'suppression de l’organisation entière.',
          },
          {
            kind: 'list',
            items: [
              'Ouvrez Paramètres, puis Exploitation.',
              'Choisissez « Supprimer l’organisation », puis « Demander la ' +
                'suppression ».',
              'Confirmez avec votre mot de passe.',
            ],
          },
          {
            kind: 'text',
            text:
              'La demande peut être annulée pendant 30 jours, au même ' +
              'endroit. Tous les membres en sont informés par un bandeau ' +
              'dans l’application. Passé ce délai, l’équipe Wousson procède ' +
              'à la suppression.',
          },
        ],
      },
      {
        title: 'Demander la suppression sans l’application',
        blocks: [
          {
            kind: 'text',
            text:
              'Si vous n’avez plus accès à l’application, ou si votre ' +
              'compte n’est rattaché à aucune organisation, écrivez à ' +
              `${CONTACT} depuis l’adresse électronique du compte, en ` +
              'précisant si la demande porte sur votre compte ou sur ' +
              'l’organisation.',
          },
          {
            kind: 'text',
            text:
              'Nous vérifions que la demande vient bien du titulaire du ' +
              'compte avant de la traiter. La suppression d’une ' +
              'organisation ne peut être demandée que par son responsable.',
          },
        ],
      },
      {
        title: 'Données supprimées',
        blocks: [
          { kind: 'text', text: 'Lorsque vous supprimez votre compte :' },
          {
            kind: 'list',
            items: [
              'votre adresse électronique et votre mot de passe sont ' +
                'détruits ;',
              'vos sessions sont fermées sur tous vos appareils ;',
              'votre numéro de téléphone et votre photo sont effacés ;',
              'votre appartenance à l’organisation est retirée.',
            ],
          },
          { kind: 'text', text: 'Lorsqu’une organisation est supprimée :' },
          {
            kind: 'list',
            items: [
              'ses fermes et toutes les saisies qu’elles portent sont ' +
                'effacées : cheptel, collectes, stocks, ventes, dépenses, ' +
                'règlements et justificatifs ;',
              'les comptes de ses membres sont supprimés, sauf ceux qui ' +
                'appartiennent aussi à une autre organisation ;',
              'son abonnement et l’historique de ses règlements ' +
                'd’abonnement sont effacés.',
            ],
          },
        ],
      },
      {
        title: 'Données conservées',
        blocks: [
          {
            kind: 'text',
            text:
              'Lorsque vous supprimez votre seul compte, votre nom reste ' +
              'affiché sur les saisies que vous avez faites. Ces écritures ' +
              'appartiennent à l’organisation, qui doit pouvoir savoir qui ' +
              'a enregistré quoi. Elles sont effacées si l’organisation est ' +
              'supprimée à son tour.',
          },
          {
            kind: 'text',
            text:
              'Lorsqu’une organisation est supprimée, Wousson conserve la ' +
              'trace de la suppression : sa date, l’identité de ' +
              'l’organisation (son nom, ses mentions légales et ses ' +
              'coordonnées) et le nombre de fermes et de membres qu’elle ' +
              'comptait. Aucune saisie n’y figure.',
          },
          {
            kind: 'text',
            text:
              'Une adresse électronique supprimée peut servir à créer un ' +
              'nouveau compte. Ce compte ne retrouve aucune donnée de ' +
              'l’ancien.',
          },
        ],
      },
      {
        title: 'Contact',
        blocks: [
          {
            kind: 'text',
            text:
              'Pour toute question sur la suppression d’un compte ou de ' +
              `données : ${CONTACT}`,
          },
        ],
      },
    ],
  },
];

/** L’éditeur, pour les pages qui en parlent hors du cadre juridique. */
export const PUBLISHER = {
  name: 'Badiar Tech',
  place: 'Koundara, République de Guinée',
  email: CONTACT,
  /**
   * Téléphone et WhatsApp de l’éditeur. Format international : `wa.me` et
   * `tel:` refusent un numéro national.
   */
  whatsapp: '+33753039497',
} as const;

/** Le numéro tel qu’il se lit, espacé par paires. */
export const WHATSAPP_DISPLAY = PHONE_DISPLAY;
