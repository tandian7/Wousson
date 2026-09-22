import type { Metadata } from 'next';

import {
  FeatureDomainPage,
  featureDomainMetadata,
  featureDomainParams,
} from '@/views/features';

type PageProps = { params: Promise<{ domaine: string }> };

export function generateStaticParams() {
  return featureDomainParams('fr');
}

export async function generateMetadata({
  params,
}: PageProps): Promise<Metadata> {
  return featureDomainMetadata('fr', (await params).domaine);
}

export default async function Page({ params }: PageProps) {
  return <FeatureDomainPage locale="fr" slug={(await params).domaine} />;
}
