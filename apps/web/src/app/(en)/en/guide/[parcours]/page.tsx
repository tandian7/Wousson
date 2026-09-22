import type { Metadata } from 'next';

import {
  GuideJourneyPage,
  guideJourneyMetadata,
  guideJourneyParams,
} from '@/views/guide';

type PageProps = { params: Promise<{ parcours: string }> };

export function generateStaticParams() {
  return guideJourneyParams('en');
}

export async function generateMetadata({
  params,
}: PageProps): Promise<Metadata> {
  return guideJourneyMetadata('en', (await params).parcours);
}

export default async function Page({ params }: PageProps) {
  return <GuideJourneyPage locale="en" slug={(await params).parcours} />;
}
