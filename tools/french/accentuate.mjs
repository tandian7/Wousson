// Reecrit en francais correct les textes affiches par l'application Flutter.
//
// Ce que l'outil touche : les litteraux de chaine des fichiers Dart, et
// seulement ceux que l'utilisateur lit. Ce qu'il ne touche jamais : les
// cles de base (`wireName`), les chemins de route, les noms de colonne,
// les variables d'environnement et les messages que PostgreSQL redige en
// anglais -- ceux-la sont compares octet pour octet.
//
// Le vocabulaire vit dans `vocabulaire.mjs`, partage avec les messages du
// serveur. Ecrit avec --write, sinon rend un rapport et ne modifie rien.

import { readFileSync, writeFileSync } from 'node:fs';
import { execSync } from 'node:child_process';

import { franciser, INTOUCHABLE, GARDER } from './vocabulaire.mjs';

const WRITE = process.argv.includes('--write');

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
