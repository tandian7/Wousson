import type { Metadata } from 'next';

import {
  HelpCategoryPage,
  helpCategoryMetadata,
  helpCategoryParams,
} from '@/views/help';

type PageProps = { params: Promise<{ categorie: string }> };

export function generateStaticParams() {
  return helpCategoryParams('en');
}

export async function generateMetadata({
  params,
}: PageProps): Promise<Metadata> {
  return helpCategoryMetadata('en', (await params).categorie);
}

export default async function Page({ params }: PageProps) {
  return <HelpCategoryPage locale="en" slug={(await params).categorie} />;
}
