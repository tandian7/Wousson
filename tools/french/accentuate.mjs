// Reecrit les textes affiches par l'application en francais correct.
//
// Ce que l'outil touche : les litteraux de chaine des fichiers Dart, et
// seulement ceux que l'utilisateur lit. Ce qu'il ne touche jamais : les
// cles de base (`wireName`), les chemins de route, les noms de colonne,
// les variables d'environnement et les messages que PostgreSQL redige en
// anglais -- ceux-la sont compares octet pour octet.
//
// Ecrit avec --write, sinon rend un rapport et ne modifie rien.

import { readFileSync, writeFileSync } from 'node:fs';
import { execSync } from 'node:child_process';

const WRITE = process.argv.includes('--write');

// --- Ce qui ne bouge sous aucun pretexte ---------------------------------

/** Chaines comparees a la reponse d'un serveur, ou ecrites en base. */
const INTOUCHABLE = new Set([
  'SocketException',
  'ClientException',
  'HandshakeException',
  'TimeoutException',
  'Failed host lookup',
  'permission denied',
  'must be owner',
  'does not exist',
  'already exists',
  'violates',
  'invalid input syntax',
  'value too long',
  'out of range',
  'overflow',
  'division by zero',
  'could not',
  'no rows',
  'json object requested',
  'stack depth',
  'canceling statement',
  'deadlock detected',
  'too large',
  '7 days',
  '14 days',
]);

/** Libelles francais deja justes, qu'une regle generale abimerait. */
const GARDER = new Set([
  'Active', // une ferme active, pas « activee »
  'Ferme active',
  'Sales', // des oeufs sales, pas des ventes
  'Il expire au bout d une heure.',
  'Historique complet',
  // « vise » y est le verbe, pas le participe : la page vise un segment.
  'PublicSitePage.${page.name} vise /$segment, absent de legal.ts',
]);

// --- Le vocabulaire ------------------------------------------------------

/** Mots dont la forme accentuee ne depend pas du contexte. */
const MOTS = {
  abandonnee: 'abandonnée',
  acces: 'accès',
  accentue: 'accentué',
  centieme: 'centième',
  changee: 'changée',
  confidentialite: 'confidentialité',
  conservees: 'conservées',
  constatee: 'constatée',
  coordonnees: 'coordonnées',
  creees: 'créées',
  decouverte: 'découverte',
  deduit: 'déduit',
  definitive: 'définitive',
  deployer: 'déployer',
  designation: 'désignation',
  desormais: 'désormais',
  echu: 'échu',
  echue: 'échue',
  emetteur: 'émetteur',
  emission: 'émission',
  enregistrees: 'enregistrées',
  erronee: 'erronée',
  etroite: 'étroite',
  evolution: 'évolution',
  generales: 'générales',
  hebergeur: 'hébergeur',
  indesirables: 'indésirables',
  intermediaire: 'intermédiaire',
  journee: 'journée',
  journees: 'journées',
  legaux: 'légaux',
  materiel: 'matériel',
  occupee: 'occupée',
  precisee: 'précisée',
  preparation: 'préparation',
  present: 'présent',
  presents: 'présents',
  proposees: 'proposées',
  reactivez: 'réactivez',
  recent: 'récent',
  recoit: 'reçoit',
  reduit: 'réduit',
  reinviter: 'réinviter',
  renseignee: 'renseignée',
  representation: 'représentation',
  resilie: 'résilié',
  resolues: 'résolues',
  responsabilites: 'responsabilités',
  retirees: 'retirées',
  soldee: 'soldée',
  troisieme: 'troisième',
  verification: 'vérification',
  accordees: 'accordées',
  cede: 'cède',
  cloture: 'clôture',
  clotures: 'clôtures',
  cloturer: 'clôturer',
  collegues: 'collègues',
  controle: 'contrôle',
  controler: 'contrôler',
  decide: 'décide',
  dernieres: 'dernières',
  fonctionnalite: 'fonctionnalité',
  fonctionnalites: 'fonctionnalités',
  identite: 'identité',
  inchanges: 'inchangés',
  modele: 'modèle',
  modeles: 'modèles',
  appele: 'appelé',
  audite: 'audité',
  boite: 'boîte',
  considerer: 'considérer',
  decimale: 'décimale',
  declares: 'déclarés',
  delai: 'délai',
  delais: 'délais',
  emettre: 'émettre',
  entiere: 'entière',
  general: 'général',
  generale: 'générale',
  plie: 'plié',
  precis: 'précis',
  prefixe: 'préfixe',
  presentation: 'présentation',
  prevenez: 'prévenez',
  probleme: 'problème',
  recente: 'récente',
  recreer: 'recréer',
  recuperation: 'récupération',
  reglee: 'réglée',
  replie: 'replié',
  retrecit: 'rétrécit',
  selectionnable: 'sélectionnable',
  traine: 'traîne',
  acceptee: 'acceptée',
  accordee: 'accordée',
  alignees: 'alignées',
  annoncee: 'annoncée',
  anterieur: 'antérieur',
  anterieure: 'antérieure',
  apparait: 'apparaît',
  apparaitront: 'apparaîtront',
  arrete: 'arrête',
  autorisee: 'autorisée',
  avalee: 'avalée',
  barree: 'barrée',
  chargee: 'chargée',
  chargees: 'chargées',
  concernee: 'concernée',
  configuree: 'configurée',
  confirmees: 'confirmées',
  conservee: 'conservée',
  corrigee: 'corrigée',
  cote: 'côté',
  creerait: 'créerait',
  datee: 'datée',
  deborde: 'déborde',
  debordement: 'débordement',
  deborder: 'déborder',
  decision: 'décision',
  definitivement: 'définitivement',
  donnee: 'donnée',
  donnees: 'données',
  exportee: 'exportée',
  parite: 'parité',
  repare: 'répare',
  reserve: 'réserve',
  declaration: 'déclaration',
  declarez: 'déclarez',
  declencheur: 'déclencheur',
  deconnecte: 'déconnecté',
  deconnecter: 'déconnecter',
  deconnexion: 'déconnexion',
  decoupe: 'découpe',
  defaut: 'défaut',
  dela: 'delà',
  depassee: 'dépassée',
  depend: 'dépend',
  designe: 'désigne',
  detectable: 'détectable',
  detectee: 'détectée',
  determinee: 'déterminée',
  determinees: 'déterminées',
  determiner: 'déterminer',
  detourne: 'détourne',
  dupliquee: 'dupliquée',
  ecarte: 'écarte',
  eclosion: 'éclosion',
  ecrans: 'écrans',
  effaces: 'effacés',
  emis: 'émis',
  emise: 'émise',
  enregistree: 'enregistrée',
  enregistres: 'enregistrés',
  entierement: 'entièrement',
  envoye: 'envoyé',
  envoyee: 'envoyée',
  etait: 'était',
  etes: 'êtes',
  etrangere: 'étrangère',
  fenetre: 'fenêtre',
  fermees: 'fermées',
  gerer: 'gérer',
  gerera: 'gérera',
  groupee: 'groupée',
  impots: 'impôts',
  injectee: 'injectée',
  interprete: 'interprète',
  invitee: 'invitée',
  lateral: 'latéral',
  legales: 'légales',
  malgre: 'malgré',
  memes: 'mêmes',
  mene: 'mène',
  meneraient: 'mèneraient',
  metier: 'métier',
  modifiee: 'modifiée',
  negatif: 'négatif',
  negative: 'négative',
  normalisee: 'normalisée',
  normalises: 'normalisés',
  numerotation: 'numérotation',
  passee: 'passée',
  piece: 'pièce',
  pieces: 'pièces',
  plutot: 'plutôt',
  portee: 'portée',
  presentes: 'présentes',
  pretend: 'prétend',
  previendra: 'préviendra',
  previent: 'prévient',
  prolongee: 'prolongée',
  proposee: 'proposée',
  quantite: 'quantité',
  ramene: 'ramène',
  ramenee: 'ramenée',
  rapportee: 'rapportée',
  rattache: 'rattaché',
  rattachee: 'rattachée',
  reception: 'réception',
  recues: 'reçues',
  reduire: 'réduire',
  reecrit: 'réécrit',
  reellement: 'réellement',
  reessai: 'réessai',
  reglees: 'réglées',
  reglez: 'réglez',
  reinitialisation: 'réinitialisation',
  renvoye: 'renvoyé',
  repond: 'répond',
  repondu: 'répondu',
  reponse: 'réponse',
  reservee: 'réservée',
  reseau: 'réseau',
  resolution: 'résolution',
  resout: 'résout',
  retablit: 'rétablit',
  retiree: 'retirée',
  reunies: 'réunies',
  reussi: 'réussi',
  selecteur: 'sélecteur',
  supprimee: 'supprimée',
  syntheses: 'synthèses',
  systeme: 'système',
  terminee: 'terminée',
  tete: 'tête',
  touchee: 'touchée',
  tracee: 'tracée',
  tronque: 'tronqué',
  unite: 'unité',
  unites: 'unités',
  verifiable: 'vérifiable',
  verifier: 'vérifier',
  vise: 'visé',
  visee: 'visée',
  alveole: 'alvéole',
  alveoles: 'alvéoles',
  annee: 'année',
  annees: 'années',
  annule: 'annulé',
  annulee: 'annulée',
  aout: 'août',
  apparaitra: 'apparaîtra',
  apres: 'après',
  arrivee: 'arrivée',
  autorise: 'autorisé',
  benefice: 'bénéfice',
  caracteres: 'caractères',
  casses: 'cassés',
  categorie: 'catégorie',
  categories: 'catégories',
  cle: 'clé',
  cles: 'clés',
  completer: 'compléter',
  confirme: 'confirmé',
  confirmee: 'confirmée',
  copiee: 'copiée',
  cout: 'coût',
  couts: 'coûts',
  creance: 'créance',
  creances: 'créances',
  credit: 'crédit',
  cree: 'créé',
  creee: 'créée',
  crees: 'créés',
  creer: 'créer',
  decembre: 'décembre',
  declarations: 'déclarations',
  declaree: 'déclarée',
  declarees: 'déclarées',
  declarer: 'déclarer',
  deja: 'déjà',
  demarrage: 'démarrage',
  depart: 'départ',
  depense: 'dépense',
  depenses: 'dépenses',
  derniere: 'dernière',
  desactive: 'désactivé',
  desactivee: 'désactivée',
  desactiver: 'désactiver',
  detail: 'détail',
  details: 'détails',
  duree: 'durée',
  ecart: 'écart',
  echec: 'échec',
  echoue: 'échoué',
  ecoule: 'écoulé',
  ecran: 'écran',
  ecrit: 'écrit',
  ecriture: 'écriture',
  ecritures: 'écritures',
  elargir: 'élargir',
  element: 'élément',
  elements: 'éléments',
  energie: 'énergie',
  entree: 'entrée',
  entrees: 'entrées',
  equipe: 'équipe',
  especes: 'espèces',
  etat: 'état',
  etats: 'états',
  ete: 'été',
  etre: 'être',
  evenement: 'événement',
  evenements: 'événements',
  expiree: 'expirée',
  fermee: 'fermée',
  fevrier: 'février',
  gere: 'gère',
  impaye: 'impayé',
  legal: 'légal',
  legale: 'légale',
  libelle: 'libellé',
  libelles: 'libellés',
  megaoctets: 'mégaoctets',
  meme: 'même',
  moitie: 'moitié',
  mortalite: 'mortalité',
  mortalites: 'mortalités',
  numero: 'numéro',
  oeuf: 'œuf',
  oeufs: 'œufs',
  operation: 'opération',
  operations: 'opérations',
  oublie: 'oublié',
  parametres: 'paramètres',
  payee: 'payée',
  perimetre: 'périmètre',
  periode: 'période',
  periodes: 'périodes',
  precedent: 'précédent',
  precedente: 'précédente',
  premiere: 'première',
  presumee: 'présumée',
  prenom: 'prénom',
  prevu: 'prévu',
  rafraichissez: 'rafraîchissez',
  ramasses: 'ramassés',
  reactiver: 'réactiver',
  realise: 'réalisé',
  recu: 'reçu',
  recus: 'reçus',
  reel: 'réel',
  reelle: 'réelle',
  reessayer: 'réessayer',
  reessayez: 'réessayez',
  reference: 'référence',
  references: 'références',
  reforme: 'réforme',
  reformes: 'réformes',
  refuse: 'refusé',
  refusee: 'refusée',
  regime: 'régime',
  reglage: 'réglage',
  reglages: 'réglages',
  reglement: 'règlement',
  reglements: 'règlements',
  regler: 'régler',
  rembourse: 'remboursé',
  remplacee: 'remplacée',
  requete: 'requête',
  resultat: 'résultat',
  resultats: 'résultats',
  resume: 'résumé',
  retabli: 'rétabli',
  retablir: 'rétablir',
  revoquee: 'révoquée',
  revoquer: 'révoquer',
  revolu: 'révolu',
  role: 'rôle',
  roles: 'rôles',
  sante: 'santé',
  securite: 'sécurité',
  succes: 'succès',
  telephone: 'téléphone',
  tres: 'très',
  utilisee: 'utilisée',
  verifie: 'vérifie',
  verifiez: 'vérifiez',
  zero: 'zéro',
};

/**
 * Chaines entieres dont le sens decide de l'accent.
 *
 * « regle » vaut « réglé » sur un statut de paiement et « règle » dans
 * « une règle de gestion » ; « du » vaut « dû » derriere un montant. Aucune
 * regle generale ne tranche : ces cas se nomment un par un.
 */
const EXACT = {
  Regle: 'Réglé',
  REGLE: 'RÉGLÉ',
  'Montant regle': 'Montant réglé',
  'Indiquez le montant regle.': 'Indiquez le montant réglé.',
  Expire: 'Expiré',
  'Mois cloture': 'Mois clôturé',
  'Contre-passe': 'Contre-passé',
  'Reste du': 'Reste dû',
  'Reste du : ': 'Reste dû : ',
  'Total du': 'Total dû',
  'A jour': 'À jour',
  'A credit': 'À crédit',
  'Mot de passe modifie.': 'Mot de passe modifié.',
  Legal: 'Légal',
  Aout: 'Août',
  Fevrier: 'Février',
  Decembre: 'Décembre',
};

const VOYELLE = 'aàâeéèêëiîïoôuûüyhAÀÂEÉÈÊËIÎÏOÔUÛÜYH';

const ELISION_LONGUE = new RegExp(
  '\\b(qu|Qu|QU|jusqu|Jusqu|JUSQU|lorsqu|Lorsqu|puisqu|quelqu) (?=[' +
    VOYELLE +
    '])',
  'g',
);

const ELISION_COURTE = new RegExp(
  '\\b([lLdDnNjJcCsSmMtT]) (?=[' + VOYELLE + '])',
  'g',
);

/**
 * Les monosyllabes que seul le contexte accentue.
 *
 * « a » est le verbe avoir devant un participe (« le lien a expiré ») et la
 * preposition partout ailleurs (« signalez-le à Wousson »). « des » devient
 * « dès » devant un article. Ces trois regles couvrent le corpus ; toute
 * phrase nouvelle qui les prend en defaut se lit dans le rapport.
 */
const PREPOSITION = new RegExp(
  '\\ba (?=(?:' +
    'l’|d’|la |le |les |un |une |des |ce |cet |cette |votre |vos |' +
    'son |sa |ses |leur |aucun|aucune|chaque|tout|toute|partir|jour|' +
    'défaut|personne|crédit|plat|deux |confirm|ne pas |' +
    'zéro|moins|nouveau|nouvelle|[A-ZÀ-Þ0-9\u0000]|' +
    '[a-zà-ÿ]+(?:er|ir|re)(?![A-Za-zÀ-ÿ])' +
    '))',
  'g',
);

/**
 * Les verbes dont seul l'auxiliaire decide.
 *
 * « la saisie se modifie » est un present ; « le mot de passe est modifié »
 * est un participe. Le seul indice fiable est l'auxiliaire qui precede, et
 * il est immediat : ni « modifie » ni « modifié » ne s'accentue au hasard.
 */
const PARTICIPE_SELON_AUXILIAIRE = {
  affiche: 'affiché',
  // Deja passe par [MOTS] : la cle porte donc l'accent du nom commun.
  'clôture': 'clôturé',
  change: 'changé',
  charge: 'chargé',
  corrige: 'corrigé',
  declare: 'déclaré',
  encaisse: 'encaissé',
  enregistre: 'enregistré',
  expire: 'expiré',
  invite: 'invité',
  modifie: 'modifié',
  nomme: 'nommé',
  prepare: 'préparé',
  signe: 'signé',
  simplifie: 'simplifié',
  supprime: 'supprimé',
  termine: 'terminé',
  traite: 'traité',
  utilise: 'utilisé',
  configure: 'configuré',
  renomme: 'renommé',
  renseigne: 'renseigné',
  // `valide` N'Y EST PAS, ET CE FUT UNE FAUTE. « Cette adresse n'est pas
  // valide » est un adjectif ; la regle l'avait tourne en « n'est pas
  // validé », qui dit autre chose. L'auxiliaire ne suffit pas a trancher
  // quand le mot est aussi un adjectif courant.
};

// `\b` ne reconnait pas une frontiere devant « être » ni « été » : les
// lettres accentuees ne sont pas des caracteres de mot pour JavaScript.
// D'ou la classe explicite.
const AUXILIAIRE = new RegExp(
  '(^|[^A-Za-zÀ-ÿ])(est|sont|a|ont|ai|as|avez|avons|avait|avaient|aura|' +
    'aurez|auront|été|être|sera|seront|serait|soit|était|suis|es|êtes|' +
    'sommes|soient)' +
    // Plusieurs adverbes peuvent s'empiler : « n'a pas encore déclaré ».
    '((?:\\s+(?:pas|déjà|bien|jamais|encore|plus|toujours))*\\s+)' +
    '(' +
    Object.keys(PARTICIPE_SELON_AUXILIAIRE).join('|') +
    ')(?![A-Za-zÀ-ÿ])',
  'g',
);

/** « non » vaut auxiliaire : « Client non renseigné », « Cause non précisée ». */
const NEGATION = new RegExp(
  '(^|[^A-Za-zÀ-ÿ])(non) (' +
    Object.keys(PARTICIPE_SELON_AUXILIAIRE).join('|') +
    ')(?![A-Za-zÀ-ÿ])',
  'g',
);

function participes(texte) {
  return texte
    .replace(
      AUXILIAIRE,
      (_, avant, aux, milieu, verbe) =>
        avant + aux + milieu + PARTICIPE_SELON_AUXILIAIRE[verbe],
    )
    .replace(
      NEGATION,
      (_, avant, non, verbe) =>
        avant + non + ' ' + PARTICIPE_SELON_AUXILIAIRE[verbe],
    );
}

/**
 * « a » ne devient « à » que devant une preposition manifeste.
 *
 * Le doute penche vers le verbe : « le lien à expiré » est une faute qui
 * saute aux yeux, tandis qu'un « a » laisse a la place d'un « à » se relit
 * sans blesser. Sont donc seuls retenus un determinant, un nom propre, une
 * interpolation, ou un infinitif.
 */
function monosyllabes(texte) {
  return texte
    .replace(PREPOSITION, 'à ')
    // « une regle » est la loi (règle) ; « montant regle » est l'argent
    // (réglé). Le determinant tranche, et lui seul.
    .replace(
      /(\b(?:la|La|une|Une|cette|Cette|les|Les|des|Des)|il|elle|on|se) regle(s?)\b/g,
      (_, avant, pluriel) => avant + ' règle' + pluriel,
    )
    .replace(/\bregle(s?)\b/g, (_, pluriel) => 'réglé' + pluriel)
    .replace(/\bdes (?=(?:la|le|les|réception)\b)/g, 'dès ')
    .replace(/-la(?![A-Za-zÀ-ÿ])/g, '-là');
}

/**
 * Restitue l'apostrophe des elisions : « l adresse » -> « l’adresse ».
 *
 * REMET AUSSI CELLE QUI EST DROITE. `"Centre d'aide"` portait bien une
 * apostrophe, mais la touche du clavier, pas celle du francais. Une seule
 * forme doit circuler, sans quoi deux libelles voisins ne se ressemblent
 * pas -- et une recherche sur « d'aide » ne trouve pas « d’aide ».
 */
function elider(texte) {
  return texte
    .replace(/([A-Za-zÀ-ÿ])'([A-Za-zÀ-ÿ])/g, '$1’$2')
    .replace(/\b([Aa])ujourd hui\b/g, '$1ujourd’hui')
    .replace(/\bAUJOURD HUI\b/g, 'AUJOURD’HUI')
    .replace(ELISION_LONGUE, '$1’')
    .replace(ELISION_COURTE, '$1’');
}

/** Applique le vocabulaire en conservant la casse du mot rencontre. */
function accentuer(texte) {
  // LES LETTRES ACCENTUEES FONT PARTIE DU MOT. Sans elles dans la classe,
  // « Paramètres » se decoupe en « Param » + « tres », et l'outil repasse
  // sur son propre travail pour produire « Paramètrès ».
  return texte.replace(/[A-Za-zÀ-ÿœŒ]+/g, (mot) => {
    const cible = MOTS[mot.toLowerCase()];
    if (cible === undefined) return mot;
    if (mot.length > 1 && mot === mot.toUpperCase()) return cible.toUpperCase();
    if (mot[0] === mot[0].toUpperCase()) {
      return cible[0].toUpperCase() + cible.slice(1);
    }
    return cible;
  });
}

/**
 * Met une interpolation Dart a l'abri le temps de la reecriture.
 *
 * `${detail == null ? ... }` et `$parcours` sont du CODE. Les accentuer
 * renomme une variable, et le fichier ne compile plus. Le masque les
 * remplace par une sentinelle sans lettre, puis les rend intacts.
 */
function masquer(texte) {
  const gardes = [];
  const masque = texte.replace(
    /\$\{[^{}]*\}|\$[A-Za-z_][A-Za-z0-9_]*/g,
    (found) => {
      gardes.push(found);
      return '\u0000' + (gardes.length - 1) + '\u0000';
    },
  );
  return { masque, gardes };
}

function demasquer(texte, gardes) {
  return texte.replace(/\u0000(\d+)\u0000/g, (_, i) => gardes[Number(i)]);
}

function franciser(texte) {
  if (EXACT[texte] !== undefined) return EXACT[texte];
  const { masque, gardes } = masquer(texte);
  // L'ordre compte : l'auxiliaire doit etre accentue avant qu'on lise le
  // participe, et le participe doit exister avant qu'on decide si « a »
  // est un verbe ou une preposition.
  const francais = monosyllabes(elider(participes(accentuer(masque))));
  return demasquer(francais, gardes);
}

// --- Reperage des litteraux ---------------------------------------------

/** Une chaine technique ne se traduit pas. */
function technique(s) {
  if (s.length < 2) return true;
  if (INTOUCHABLE.has(s) || GARDER.has(s)) return true;
  if (/^[a-z0-9_]+$/.test(s)) return true; // cle, wireName
  // Une variable d'environnement porte un tiret bas. Sans cette condition,
  // « DEPENSES » -- un en-tete de colonne passe en majuscules par le code
  // -- serait pris pour une cle et resterait seul sans accent.
  if (/^[A-Z0-9]+(_[A-Z0-9]+)+$/.test(s)) return true;
  // Un chemin de fichier, meme construit par interpolation :
  // `${Directory.current.path}/../web/src/content/legal.ts`.
  if (/^\S*\/\S*$/.test(s) && /\.(ts|dart|mjs|json|md|html|css|sql)\b/.test(s)) {
    return true;
  }
  // Un `toString()` de diagnostic : `AccessScope(organization: $x, role: $y)`.
  // Ses etiquettes reprennent les noms de champs, pas la langue du produit.
  if (/^[A-Z]\w+\([a-z]\w*: \$/.test(s)) return true;
  if (/^[a-z0-9_\-/.:]+$/.test(s)) return true; // chemin, slug
  if (/^https?:/.test(s)) return true;
  // Une route, meme avec parametre de requete et interpolation :
  // `/parametres?tab=${tab.slug}` s'accentuerait en une page absente.
  if (s.startsWith('/')) return true;
  // Une liste de colonnes, y compris tronquee par une concatenation :
  // `'id, email, role, '` porte `role`, qui n'est pas un libelle.
  if (/^[a-z0-9_]+(\s*,\s*[a-z0-9_()!:.*]*)+\s*$/.test(s)) return true;
  if (/^[^A-Za-z]*$/.test(s)) return true; // ponctuation, nombres
  return false;
}

/**
 * Les litteraux d'une ligne de code, commentaires exclus.
 *
 * Rend `null` quand la ligne ne se lit pas de facon sure : une
 * interpolation qui contient elle-meme une apostrophe
 * (`${x ? 'oui' : 'non'}`) decoupe la ligne aux mauvais endroits, et
 * reecrire sur ce decoupage casserait le code. Ces lignes sont signalees,
 * pas devinees.
 */
function litteraux(ligne) {
  const t = ligne.trimStart();
  if (t.startsWith('//') || t.startsWith('*') || t.startsWith('/*')) return [];
  if (/^(import|export|part)\b/.test(t)) return [];
  if (ligne.includes("\\'") || ligne.includes('\\"')) return null;

  const trouves = [];
  for (const re of [/'([^'\n]*)'/g, /"([^"\n]*)"/g]) {
    re.lastIndex = 0;
    let m;
    while ((m = re.exec(ligne))) {
      // Un `${` sans son `}` signe un decoupage faux.
      if (/\$\{[^}]*$/.test(m[1])) return null;
      trouves.push({ debut: m.index + 1, texte: m[1] });
    }
  }
  return trouves;
}

// --- Parcours ------------------------------------------------------------

const fichiers = execSync(
  'git ls-files "apps/app/lib/**/*.dart" "apps/app/test/**/*.dart"',
  { encoding: 'utf8' },
)
  .trim()
  .split('\n');

const rapport = [];
const sautees = [];
let touches = 0;

for (const f of fichiers) {
  const lignes = readFileSync(f, 'utf8').split('\n');
  let modifie = false;

  lignes.forEach((ligne, i) => {
    let sortie = ligne;
    const brut = litteraux(ligne);
    if (brut === null) {
      if (/[a-z]{3} [a-z]{3}/.test(ligne)) sautees.push(f + ':' + (i + 1));
      return;
    }
    // De droite a gauche : les positions des litteraux precedents restent
    // valides meme quand un remplacement change la longueur.
    const trouves = brut.sort((a, b) => b.debut - a.debut);

    for (const { debut, texte } of trouves) {
      if (technique(texte)) continue;
      const neuf = franciser(texte);
      if (neuf === texte) continue;
      sortie =
        sortie.slice(0, debut) + neuf + sortie.slice(debut + texte.length);
      rapport.push(f + ':' + (i + 1) + '\n  - ' + texte + '\n  + ' + neuf);
      touches++;
    }

    if (sortie !== ligne) {
      lignes[i] = sortie;
      modifie = true;
    }
  });

  if (modifie && WRITE) writeFileSync(f, lignes.join('\n'), 'utf8');
}

console.log(rapport.join('\n'));

if (sautees.length > 0) {
  console.log('\nLignes a reprendre a la main (' + sautees.length + ') :');
  console.log(sautees.map((l) => '  ' + l).join('\n'));
}

console.log(
  '\n' + touches + (WRITE ? ' chaines reecrites.' : ' chaines a reecrire.'),
);
