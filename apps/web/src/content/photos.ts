import type { StaticImageData } from 'next/image';

import eleveuse from '@/assets/photos/eleveuse.webp';
import pouleNid from '@/assets/photos/poule-nid.webp';
import poulailler from '@/assets/photos/poulailler.webp';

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
  pouleNid:
    'Une poule rousse dans un nid de paille, à l’intérieur du poulailler.',
});
