/**
 * Le blog : des articles pour les éleveurs de pondeuses.
 *
 * CE QUE WOUSSON CALCULE, JAMAIS COMMENT. Un article explique un geste ou
 * une façon de lire sa ferme ; il ne donne ni formule, ni dénominateur, ni
 * composition de coût. Les règles de saisie (refus, clôture, devise
 * unique) peuvent s’y dire.
 *
 * Même architecture que le guide : des données typées, versionnées.
 * Publier un article, c’est ajouter un objet, dans les deux langues, avec
 * le même slug.
 */

export type BlogSection = {
  readonly title?: string;
  readonly body: readonly string[];
};

export type BlogArticle = {
  readonly slug: string;
  readonly title: string;
  /** Une phrase, sur la carte et en chapeau de l’article. */
  readonly summary: string;
  /** Date de publication, AAAA-MM-JJ. */
  readonly published: string;
  readonly sections: readonly BlogSection[];
};

/** Du plus récent au plus ancien. */
export const BLOG_ARTICLES: readonly BlogArticle[] = [
  {
    slug: 'tenir-la-collecte-au-quotidien',
    title: 'Tenir la collecte au jour le jour',
    summary:
      'Une collecte par jour, saisie en quelques gestes : ce qui fait un ' +
      'cahier de ponte fiable.',
    published: '2026-09-27',
    sections: [
      {
        body: [
          'La collecte est le geste le plus répété d’une ferme de pondeuses. ' +
            'C’est aussi celui dont dépendent tous les chiffres suivants : ' +
            'une journée oubliée ou comptée deux fois fausse le mois entier.',
        ],
      },
      {
        title: 'Une collecte par jour et par ferme',
        body: [
          'Wousson accepte une seule collecte par jour et par ferme, sans ' +
            'horaire imposé : vous ramassez quand vous ramassez. Si la ' +
            'journée est déjà enregistrée, on la corrige ; on ne la saisit ' +
            'pas une seconde fois.',
        ],
      },
      {
        title: 'Compter comme sur le terrain',
        body: [
          'Les œufs se comptent en alvéoles de 30, puis à l’unité. Les ' +
            'cassés et les sales se notent à part, au même moment. Le total ' +
            'se fait pendant la saisie.',
        ],
      },
      {
        title: 'Rattraper un jour oublié',
        body: [
          'Une journée passée reste enregistrable, même des mois plus tard. ' +
            'Seules une date future et un mois déjà clôturé sont refusés. ' +
            'Le cahier papier des années précédentes peut ainsi être repris.',
        ],
      },
    ],
  },
  {
    slug: 'poussins-et-pondeuses',
    title: 'Poussins et pondeuses : deux populations, un seul cheptel',
    summary:
      'Pourquoi Wousson compte les poussins à part, et comment un poussin ' +
      'devient pondeuse.',
    published: '2026-09-27',
    sections: [
      {
        body: [
          'Une ferme de pondeuses élève souvent deux populations en même ' +
            'temps : les poussins qui grandissent, et les pondeuses qui ' +
            'produisent. Les mélanger dans un seul chiffre brouille tout ce ' +
            'qu’on veut lire ensuite.',
        ],
      },
      {
        title: 'Une catégorie, pas un nouvel objet',
        body: [
          'Dans Wousson, la catégorie est portée par chaque mouvement : un ' +
            'arrivage, une mortalité ou une réforme dit s’il concerne des ' +
            'poussins ou des pondeuses. Il n’y a rien à créer avant de ' +
            'commencer.',
        ],
      },
      {
        title: 'La mise en ponte, un geste',
        body: [
          'Un poussin ne devient pas pondeuse avec l’âge : il le devient ' +
            'quand vous le décidez, par une mise en ponte. Le nombre de bêtes ' +
            'ne change pas, seule leur catégorie change.',
        ],
      },
      {
        title: 'Un effectif qui se tient à jour',
        body: [
          'L’effectif ne se saisit jamais. Il se refait à partir des ' +
            'mouvements enregistrés, pour chaque catégorie, et chaque ' +
            'indicateur regarde la population qui le concerne.',
        ],
      },
    ],
  },
  {
    slug: 'ce-que-rapporte-une-alveole',
    title: 'Savoir ce que rapporte une alvéole',
    summary:
      'Le coût de production par alvéole et la marge nette, sans tableur ' +
      'et sans calcul à la main.',
    published: '2026-09-27',
    sections: [
      {
        body: [
          'À la fin du mois, deux questions reviennent : combien m’a coûté ' +
            'une alvéole, et combien ai-je vraiment gagné ? Sans outil, on y ' +
            'répond de mémoire, souvent trop tard pour décider.',
        ],
      },
      {
        title: 'Saisir ce qui se passe, au moment où ça se passe',
        body: [
          'Dépenses, ventes et encaissements s’enregistrent quand ils ont ' +
            'lieu, avec leurs justificatifs. Ce qui reste dû devient une ' +
            'créance, que l’on suit jusqu’au règlement.',
        ],
      },
      {
        title: 'Lire, pas recalculer',
        body: [
          'Wousson rassemble ces saisies et affiche le coût de production ' +
            'par alvéole et la marge nette, pour le jour, le mois ou ' +
            'l’année. Personne ne retape un chiffre.',
        ],
      },
      {
        title: 'Un mois clôturé ne bouge plus',
        body: [
          'Une fois le mois clôturé, ses chiffres sont figés. Ce que vous ' +
            'avez présenté à un associé ou à une banque reste vrai le mois ' +
            'suivant.',
        ],
      },
    ],
  },
];
