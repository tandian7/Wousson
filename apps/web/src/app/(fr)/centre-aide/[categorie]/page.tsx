import type { Metadata } from 'next';

import {
  HelpCategoryPage,
  helpCategoryMetadata,
  helpCategoryParams,
} from '@/views/help';

type PageProps = { params: Promise<{ categorie: string }> };

export function generateStaticParams() {
  return helpCategoryParams('fr');
}

export async function generateMetadata({
  params,
}: PageProps): Promise<Metadata> {
  return helpCategoryMetadata('fr', (await params).categorie);
}

export default async function Page({ params }: PageProps) {
  return <HelpCategoryPage locale="fr" slug={(await params).categorie} />;
}
