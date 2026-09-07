/**
 * Tarification.
 *
 * AUCUN MONTANT N'EST INVENTE ICI. La table `plans` de `supabase` porte le
 * catalogue commercial, et cette page le publie. Un prix ecrit a cote de ce
 * que le serveur applique serait un prix que personne ne facture.
 *
 * Vider ce tableau ramene le bandeau d'attente a la place de la grille :
 * aucune page ne change, ni dans un sens ni dans l'autre.
 */

export type BillingInterval = 'month' | 'year';

export const INTERVAL_LABEL: Record<BillingInterval, string> = {
  month: 'par mois',
  year: 'par an',
};

/**
 * Une offre du catalogue.
 *
 * Les champs reprennent exactement les colonnes de `public.plans` : ce qui
 * se publie ici est ce que le serveur applique, et non une brochure ecrite
 * a cote.
 *
 * `null` sur une limite signifie « sans limite », comme en base.
 */
export type PricingPlan = {
  readonly code: string;
  readonly name: string;
  readonly description: string;
  readonly priceAmount: number;
  readonly currency: string;

  /**
   * Les autres devises dans lesquelles l'offre se règle.
   *
   * PAS UNE CONVERSION. Chaque montant est un prix publié, rond dans sa
   * monnaie, et révisé à la main. Un prix qui suivrait le change bougerait
   * tout seul entre deux visites.
   */
  readonly alternativePrices?: readonly {
    readonly amount: number;
    readonly currency: string;
  }[];

  readonly billingInterval: BillingInterval;
  readonly trialDays: number;
  readonly maxFarms: number | null;
  readonly maxUsers: number | null;
  readonly historyMonths: number | null;
};

/**
 * Les offres publiees.
 *
 * UNE SEULE, ET C'EST UN CHOIX. Une grille a trois colonnes se construit
 * quand on sait ce qui sépare les clients ; on ne le sait pas encore.
 * Ajouter une ligne ici fera apparaître la colonne sans qu'aucune page ne
 * change.
 *
 * CES CHIFFRES DOIVENT CORRESPONDRE À `public.plans`. Le serveur applique
 * ce qu'il a en base ; cette page ne fait que le publier. Une divergence
 * afficherait un prix que personne ne facture — voir la migration
 * `20260901082457_abonnement_et_lecture_seule.sql`.
 */
export const PRICING_PLANS: readonly PricingPlan[] = [
  {
    code: 'standard',
    name: 'Wousson',
    description:
      'Toutes les fonctionnalités, sans limite de fermes ni ' +
      "d'utilisateurs.",
    priceAmount: 150000,
    currency: 'GNF',
    // Le propriétaire d'une ferme guinéenne vit souvent en Europe : il
    // paie l'abonnement, sa famille ou son gérant tient l'exploitation.
    // Ni PayPal ni Stripe ne facturent en GNF, d'où ce second prix.
    alternativePrices: [{ amount: 17, currency: 'EUR' }],
    billingInterval: 'month',
    trialDays: 14,
    maxFarms: null,
    maxUsers: null,
    historyMonths: null,
  },
];

/**
 * Sur quoi une offre se differencie.
 *
 * CES QUATRE DIMENSIONS SONT REELLES : ce sont les colonnes de limite de
 * `public.plans`, et elles sont appliquees par le serveur, jamais seulement
 * masquees dans l'interface. Les publier avant les montants dit honnetement
 * comment l'offre sera construite, sans prejuger de son prix.
 */
export type PricingDimension = {
  readonly title: string;
  readonly body: string;
};

export const PRICING_DIMENSIONS: readonly PricingDimension[] = [
  {
    title: 'Le nombre de fermes',
    body:
      'Une exploitation avec un seul site et une exploitation qui en tient ' +
      'quatre ne font pas le même usage du produit. La limite est portée ' +
      "par l'offre et vérifiée à la création d'une ferme.",
  },
  {
    title: 'Le nombre de membres',
    body:
      'Agents de terrain, gestionnaires et responsables comptent tous comme ' +
      'des membres. Un membre désactivé ne compte plus : il garde son ' +
      'historique sans occuper une place.',
  },
  {
    title: "La profondeur d'historique",
    body:
      'Combien de mois de saisies restent consultables. Rien ne se supprime ' +
      "jamais dans Wousson ; c'est la lecture des périodes anciennes qui " +
      "dépend de l'offre.",
  },
  {
    title: 'La période et la durée',
    body:
      "Mensuel ou annuel, avec une période d'essai exprimée en jours. Les " +
      'deux sont des champs du catalogue, pas une promesse commerciale ' +
      'écrite à part.',
  },
];

/**
 * Ce que toute offre comprend.
 *
 * VERIFIABLE AUJOURD'HUI. Chaque ligne correspond a une fonctionnalite
 * marquee `available` dans `features.ts`. Rien de ce qui est « en
 * developpement » ne figure ici : on ne vend pas ce qui n'existe pas.
 */
export const PRICING_INCLUDED: readonly string[] = [
  'Le suivi du cheptel et de ses mouvements, recalculé depuis les événements',
  'La collecte quotidienne en alvéoles, avec le taux de ponte',
  'Les déclarations de mortalité et leurs causes',
  "Les stocks, les sorties d'aliment et l'autonomie en jours",
  'Les ventes, les créances et leur ordre de relance',
  'Les pièces numérotées : facture, reçu, bon d’entrée, bon de sortie',
  'Les dépenses avec justificatifs',
  'Les marges et le coût de production par alvéole',
  'Le suivi par jour, par mois et par année',
  'Les quatre rôles et leurs permissions',
  "L'isolation des données, tenue par la base et non par l'interface",
  'Le téléphone, la tablette et le navigateur, sans supplément',
];
