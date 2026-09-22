import type { StaticImageData } from 'next/image';

import alveole from '@/assets/photos/alveole.webp';
import eleveuse from '@/assets/photos/eleveuse.webp';
import grain from '@/assets/photos/grain.webp';
import oeufs from '@/assets/photos/oeufs.webp';
import oeufsCarton from '@/assets/photos/oeufs-carton.webp';
import plateauxOeufs from '@/assets/photos/plateaux-oeufs.webp';
import pondeuses from '@/assets/photos/pondeuses.webp';
import pouleNid from '@/assets/photos/poule-nid.webp';
import poulailler from '@/assets/photos/poulailler.webp';
import poules from '@/assets/photos/poules.webp';

/**
 * Les photos du site.
 *
 * TOUTES SOUS LICENCE UNSPLASH : usage commercial permis, attribution non
 * requise. On la garde quand même, ici et dans `src/assets/photos/CREDITS.md`,
 * pour pouvoir retrouver chaque image à sa source.
 *
 * Changer une photo, c’est changer une ligne ici : les pages ne nomment
 * jamais un fichier. L’image est la même dans les deux langues ; seul son
 * texte alternatif se traduit (`en/photos.ts`).
 */
export type Photo = {
  readonly src: StaticImageData;
  readonly alt: string;
  readonly credit: { readonly author: string; readonly url: string };
};

function unsplash(id: string) {
  return `https://unsplash.com/photos/${id}`;
}

const SOURCES = {
  poulailler: {
    src: poulailler,
    credit: { author: 'Brooke Cagle', url: unsplash('EenUxvVltMs') },
  },
  eleveuse: {
    src: eleveuse,
    credit: { author: 'Richard Nyoni', url: unsplash('UjedlgwrrnM') },
  },
  pondeuses: {
    src: pondeuses,
    credit: { author: 'Brett Jordan', url: unsplash('tp9Y4_w9DIA') },
  },
  alveole: {
    src: alveole,
    credit: { author: 'Erol Ahmed', url: unsplash('leOh1CzRZVQ') },
  },
  grain: {
    src: grain,
    credit: { author: 'Ali Mkumbwa', url: unsplash('s8Kzx7C6yqo') },
  },
  plateauxOeufs: {
    src: plateauxOeufs,
    credit: { author: 'Creab ThePolymath', url: unsplash('rY56zxvWnKs') },
  },
  oeufs: {
    src: oeufs,
    credit: { author: 'Peter Werkman', url: unsplash('d6oEre5qMkQ') },
  },
  oeufsCarton: {
    src: oeufsCarton,
    credit: { author: 'Jakub Kapusnak', url: unsplash('Hj53USePB1E') },
  },
  poules: {
    src: poules,
    credit: { author: 'Ben Moreland', url: unsplash('8wWpDF4Av-Y') },
  },
  pouleNid: {
    src: pouleNid,
    credit: { author: 'Ian Murray', url: unsplash('XwWCK-18RjI') },
  },
} as const;

export type PhotoKey = keyof typeof SOURCES;

export type PhotoSet = Readonly<Record<PhotoKey, Photo>>;

/** Les photos, avec leurs textes alternatifs dans une langue. */
export function photoSet(alts: Readonly<Record<PhotoKey, string>>): PhotoSet {
  const set = {} as Record<PhotoKey, Photo>;
  for (const key of Object.keys(SOURCES) as PhotoKey[]) {
    set[key] = { ...SOURCES[key], alt: alts[key] };
  }
  return set;
}

export const PHOTOS = photoSet({
  poulailler:
    'Des poules pondeuses rousses et blanches dans un poulailler au sol.',
  eleveuse: 'Une jeune éleveuse sourit en tenant une poule dans ses bras.',
  pondeuses: 'Un groupe de pondeuses rousses devant l’entrée d’un poulailler.',
  alveole: 'Une alvéole en carton remplie d’œufs bruns, vue de dessus.',
  grain: 'Des mains laissent couler une poignée de grain.',
  plateauxOeufs: 'Une main prend un œuf sur une pile d’alvéoles pleines.',
  oeufs: 'Des œufs bruns alignés dans leur alvéole, en gros plan.',
  oeufsCarton: 'Des œufs bruns et blancs dans une boîte en carton.',
  poules: 'Cinq poules rousses dans une cour de ferme, devant une grange.',
  pouleNid:
    'Une poule rousse dans un nid de paille, à l’intérieur du poulailler.',
});

/** La photo d’en-tête de chaque domaine qui a sa page. */
export const DOMAIN_PHOTOS: Readonly<Record<string, PhotoKey>> = {
  cheptel: 'pondeuses',
  production: 'alveole',
  'aliment-stocks': 'grain',
  'depenses-ventes': 'plateauxOeufs',
  creances: 'oeufs',
  pieces: 'oeufsCarton',
  indicateurs: 'poules',
};
