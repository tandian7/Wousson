import Image from 'next/image';

import mark from '@/assets/brand/wousson-mark.svg';
import { SITE_NAME } from '@/content/site';

/**
 * Le logo : la marque au-dessus du mot, comme `wousson-logo/lockup/`.
 *
 * Le mot est du texte et non celui du SVG : chargé comme image, un SVG ne
 * voit pas la police du site et retomberait sur celle du système. Graisse
 * 800 et interlettrage de -3 %, comme le veut `wousson-logo/README.md` ;
 * l’écart entre marque et mot vaut la moitié de la largeur de la marque.
 */
export function BrandLockup() {
  return (
    <div className="flex aspect-[16/10] flex-col items-center justify-center rounded-card border border-blue-light-2 bg-surface shadow-card">
      <Image src={mark} alt="" width={96} height={120} priority />
      <p className="mt-12 text-5xl font-extrabold tracking-[-0.03em]">
        {SITE_NAME}
      </p>
    </div>
  );
}
