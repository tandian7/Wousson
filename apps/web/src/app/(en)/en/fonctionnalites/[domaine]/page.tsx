import type { Metadata } from 'next';

import {
  FeatureDomainPage,
  featureDomainMetadata,
  featureDomainParams,
} from '@/views/features';

type PageProps = { params: Promise<{ domaine: string }> };

export function generateStaticParams() {
  return featureDomainParams('en');
}

export async function generateMetadata({
  params,
}: PageProps): Promise<Metadata> {
  return featureDomainMetadata('en', (await params).domaine);
}

export default async function Page({ params }: PageProps) {
  return <FeatureDomainPage locale="en" slug={(await params).domaine} />;
}
