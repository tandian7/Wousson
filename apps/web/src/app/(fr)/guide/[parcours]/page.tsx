import type { Metadata } from 'next';

import {
  GuideJourneyPage,
  guideJourneyMetadata,
  guideJourneyParams,
} from '@/views/guide';

type PageProps = { params: Promise<{ parcours: string }> };

export function generateStaticParams() {
  return guideJourneyParams('fr');
}

export async function generateMetadata({
  params,
}: PageProps): Promise<Metadata> {
  return guideJourneyMetadata('fr', (await params).parcours);
}

export default async function Page({ params }: PageProps) {
  return <GuideJourneyPage locale="fr" slug={(await params).parcours} />;
}
