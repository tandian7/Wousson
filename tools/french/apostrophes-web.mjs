// Une seule apostrophe sur le site public.
//
// POURQUOI. Le site melangeait les deux : 410 apostrophes droites a cote
// de 73 typographiques, parfois dans la meme page. Depuis que
// l'application ecrit « Guide d’utilisation », un lien du menu et la page
// qu'il ouvre ne s'ecrivent plus pareil. Et une recherche sur « d'aide »
// ne trouve pas « d’aide » : c'est le lecteur qui paie l'incoherence.
//
// CE QU'IL NE TOUCHE PAS : le code. Une apostrophe droite entre deux
// lettres ne peut pas etre un delimiteur de chaine TypeScript -- celui-ci
// est precede d'un espace, d'une virgule ou d'une parenthese. Restent le
// texte des chaines a guillemets doubles, les gabarits, le JSX, et les
// echappements `\'` a l'interieur des chaines a guillemets simples.
//
// LES ACCENTS, EUX, SONT DEJA LA. Le site les porte depuis toujours ; les
// mots sans accent qu'on y trouve sont des ancres d'URL (`cout-alveole`),
// qui doivent le rester.
//
//   node tools/french/apostrophes-web.mjs           rapport, n'ecrit rien
//   node tools/french/apostrophes-web.mjs --write   applique

import { readFileSync, writeFileSync } from 'node:fs';
import { execSync } from 'node:child_process';

const WRITE = process.argv.includes('--write');

const LETTRE = 'A-Za-zÀ-ÿ';
// `l\'adresse` dans une chaine a guillemets simples : l'echappement tombe
// avec l'apostrophe droite, `l’adresse` n'en a plus besoin.
const ECHAPPEE = new RegExp(`([${LETTRE}])\\\\'([${LETTRE}])`, 'g');
const DROITE = new RegExp(`([${LETTRE}])'([${LETTRE}])`, 'g');

const fichiers = execSync(
  'git ls-files "apps/web/src/**/*.ts" "apps/web/src/**/*.tsx"',
  { encoding: 'utf8' },
)
  .trim()
  .split('\n');

let total = 0;
const touches = [];

for (const f of fichiers) {
  const avant = readFileSync(f, 'utf8');
  const apres = avant.replace(ECHAPPEE, '$1’$2').replace(DROITE, '$1’$2');
  if (apres === avant) continue;

  const compte =
    (avant.match(ECHAPPEE)?.length ?? 0) + (avant.match(DROITE)?.length ?? 0);
  total += compte;
  touches.push(`${f} : ${compte}`);
  if (WRITE) writeFileSync(f, apres, 'utf8');
}

console.log(touches.join('\n'));
console.log(
  `\n${total} apostrophe(s) dans ${touches.length} fichier(s)` +
    (WRITE ? ' — appliquees.' : ". Relancer avec --write pour appliquer."),
);
