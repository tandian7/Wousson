import Image from 'next/image';

import type { Screenshot } from '@/content/screens';

/** Une capture de l’application, posée dans une fenêtre de navigateur. */
export function BrowserFrame({
  screen,
  priority = false,
  onDark = false,
}: {
  screen: Screenshot;
  priority?: boolean;
  /** Posée sur le bandeau bleu : la légende passe en blanc. */
  onDark?: boolean;
}) {
  return (
    <figure>
      <div className="overflow-hidden rounded-card border border-blue-light-2 bg-surface shadow-raised">
        <div
          aria-hidden="true"
          className="flex items-center gap-1.5 border-b border-blue-light-2 bg-blue-lightest px-3 py-2"
        >
          <span className="size-2.5 rounded-full bg-blue-light-2" />
          <span className="size-2.5 rounded-full bg-blue-light-2" />
          <span className="size-2.5 rounded-full bg-blue-light-2" />
          <span className="ml-3 h-4 max-w-56 flex-1 rounded-control bg-surface" />
        </div>
        <Image
          src={screen.src}
          alt={screen.alt}
          priority={priority}
          sizes="(min-width: 1152px) 1104px, 100vw"
          className="h-auto w-full"
        />
      </div>
      <figcaption
        className={`mt-3 text-center text-sm ${onDark ? 'text-surface/80' : 'text-blue-primary/70'}`}
      >
        {screen.caption}
      </figcaption>
    </figure>
  );
}
