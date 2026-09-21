import { Card } from '@/components/ui';
import type { Feature } from '@/content/features';

/** Une fonctionnalité : ce qu’elle fait, puis ce qu’elle couvre. */
export function FeatureCard({ feature }: { feature: Feature }) {
  return (
    <Card as="article">
      <h3 className="text-lg font-bold">{feature.title}</h3>
      <p className="mt-2 leading-relaxed text-blue-primary/75">
        {feature.summary}
      </p>
      <ul className="mt-4 space-y-2">
        {feature.details.map((detail) => (
          <li
            key={detail}
            className="flex gap-2 text-sm leading-relaxed text-blue-primary/75"
          >
            <span
              aria-hidden="true"
              className="mt-2 h-1 w-1 shrink-0 rounded-full bg-blue-primary/40"
            />
            <span>{detail}</span>
          </li>
        ))}
      </ul>
    </Card>
  );
}
