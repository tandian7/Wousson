import type { MockScreen } from '@/content/mockups';

/**
 * Un écran de l’application, dessiné en HTML.
 *
 * PAS UNE CAPTURE : aucune donnée réelle ne quitte la base pour illustrer
 * le site. Le dessin reprend les tokens et les libellés de l’application,
 * et se lit comme une image : un lecteur d’écran entend `summary`, pas
 * trente fragments de chiffres.
 */
export function PhoneMockup({
  screen,
  float = false,
  onDark = false,
}: {
  screen: MockScreen;
  float?: boolean;
  /** Posé sur le bandeau bleu : la légende passe en blanc. */
  onDark?: boolean;
}) {
  const max = screen.chart ? Math.max(...screen.chart.values) : 0;
  const min = screen.chart ? Math.min(...screen.chart.values) : 0;

  return (
    <figure className="mx-auto w-full max-w-72">
      <div
        role="img"
        aria-label={screen.summary}
        className={`rounded-device border-[10px] border-blue-primary bg-surface p-4 shadow-raised ${float ? 'animate-float' : ''}`}
      >
        <div aria-hidden="true">
          <div className="mx-auto mb-4 h-1.5 w-16 rounded-full bg-blue-light-2" />
          <p className="text-xs text-blue-primary/60">{screen.subtitle}</p>
          <p className="text-lg font-bold">{screen.title}</p>

          <div className="mt-3 grid grid-cols-2 gap-2">
            {screen.stats.map((stat) => (
              <div
                key={stat.label}
                className="rounded-control bg-blue-lightest p-2.5"
              >
                <p className="text-micro text-blue-primary/70">{stat.label}</p>
                <p className="text-lg leading-tight font-bold">{stat.value}</p>
                {stat.hint ? (
                  <p className="text-micro text-blue-primary/60">{stat.hint}</p>
                ) : null}
              </div>
            ))}
          </div>

          {screen.chart ? (
            <div className="mt-3 rounded-control border border-blue-lightest p-2.5">
              <p className="text-micro text-blue-primary/70">
                {screen.chart.label}
              </p>
              <div className="mt-2 flex h-14 items-end gap-1.5">
                {screen.chart.values.map((value, index, values) => (
                  <span
                    key={index}
                    className={`flex-1 rounded-t-sm ${index === values.length - 1 ? 'bg-blue-primary' : 'bg-blue-light'}`}
                    style={{
                      height: `${35 + ((value - min) / Math.max(max - min, 1)) * 65}%`,
                    }}
                  />
                ))}
              </div>
            </div>
          ) : null}

          {screen.rowsTitle ? (
            <p className="mt-3 text-micro font-medium tracking-wide text-blue-primary/60 uppercase">
              {screen.rowsTitle}
            </p>
          ) : null}
          <ul className="mt-1.5 divide-y divide-blue-lightest">
            {screen.rows.map((row) => (
              <li
                key={row.label}
                className="flex items-center justify-between gap-2 py-2"
              >
                <span className="min-w-0">
                  <span className="block truncate text-sm font-medium">
                    {row.label}
                  </span>
                  {row.detail ? (
                    <span className="block text-micro text-blue-primary/60">
                      {row.detail}
                    </span>
                  ) : null}
                </span>
                <span
                  className={`shrink-0 text-sm font-bold ${row.alert ? 'rounded-control bg-red-lightest px-1.5 text-red-accent' : ''}`}
                >
                  {row.value}
                </span>
              </li>
            ))}
          </ul>
        </div>
      </div>
      <figcaption
        className={`mt-3 text-center text-xs ${onDark ? 'text-surface/70' : 'text-blue-primary/60'}`}
      >
        Écran de l’application, données d’exemple
      </figcaption>
    </figure>
  );
}
