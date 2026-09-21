import type { StaticImageData } from 'next/image';

import alveole from '@/assets/photos/alveole.webp';
import eleveuse from '@/assets/photos/eleveuse.webp';
import equipe from '@/assets/photos/equipe.webp';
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
 * jamais un fichier.
 */
export type Photo = {
  readonly src: StaticImageData;
  readonly alt: string;
  readonly credit: { readonly author: string; readonly url: string };
};

function unsplash(id: string) {
  return `https://unsplash.com/photos/${id}`;
}

export const PHOTOS = {
  poulailler: {
    src: poulailler,
    alt: 'Des poules pondeuses rousses et blanches dans un poulailler au sol.',
    credit: { author: 'Brooke Cagle', url: unsplash('EenUxvVltMs') },
  },
  eleveuse: {
    src: eleveuse,
    alt: 'Une jeune éleveuse sourit en tenant une poule dans ses bras.',
    credit: { author: 'Richard Nyoni', url: unsplash('UjedlgwrrnM') },
  },
  equipe: {
    src: equipe,
    alt: 'Une équipe en blouse et masque examine des poules dans un élevage.',
    credit: { author: 'Creab ThePolymath', url: unsplash('e83gkmG_yW8') },
  },
  pondeuses: {
    src: pondeuses,
    alt: 'Un groupe de pondeuses rousses devant l’entrée d’un poulailler.',
    credit: { author: 'Brett Jordan', url: unsplash('tp9Y4_w9DIA') },
  },
  alveole: {
    src: alveole,
    alt: 'Une alvéole en carton remplie d’œufs bruns, vue de dessus.',
    credit: { author: 'Erol Ahmed', url: unsplash('leOh1CzRZVQ') },
  },
  grain: {
    src: grain,
    alt: 'Des mains laissent couler une poignée de grain.',
    credit: { author: 'Ali Mkumbwa', url: unsplash('s8Kzx7C6yqo') },
  },
  plateauxOeufs: {
    src: plateauxOeufs,
    alt: 'Une main prend un œuf sur une pile d’alvéoles pleines.',
    credit: { author: 'Creab ThePolymath', url: unsplash('rY56zxvWnKs') },
  },
  oeufs: {
    src: oeufs,
    alt: 'Des œufs bruns alignés dans leur alvéole, en gros plan.',
    credit: { author: 'Peter Werkman', url: unsplash('d6oEre5qMkQ') },
  },
  oeufsCarton: {
    src: oeufsCarton,
    alt: 'Des œufs bruns et blancs dans une boîte en carton.',
    credit: { author: 'Jakub Kapusnak', url: unsplash('Hj53USePB1E') },
  },
  poules: {
    src: poules,
    alt: 'Cinq poules rousses dans une cour de ferme, devant une grange.',
    credit: { author: 'Ben Moreland', url: unsplash('8wWpDF4Av-Y') },
  },
  pouleNid: {
    src: pouleNid,
    alt: 'Une poule rousse dans un nid de paille, à l’intérieur du poulailler.',
    credit: { author: 'Ian Murray', url: unsplash('XwWCK-18RjI') },
  },
} as const satisfies Record<string, Photo>;

/** La photo d’en-tête de chaque domaine qui a sa page. */
export const DOMAIN_PHOTOS: Readonly<Record<string, Photo>> = {
  cheptel: PHOTOS.pondeuses,
  production: PHOTOS.alveole,
  'aliment-stocks': PHOTOS.grain,
  'depenses-ventes': PHOTOS.plateauxOeufs,
  creances: PHOTOS.oeufs,
  pieces: PHOTOS.oeufsCarton,
  indicateurs: PHOTOS.poules,
};
