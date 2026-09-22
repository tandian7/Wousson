import type { Metadata } from 'next';

import {
  LegalDocumentPage,
  legalDocumentMetadata,
  legalDocumentParams,
} from '@/views/legal';

type PageProps = { params: Promise<{ document: string }> };

export function generateStaticParams() {
  return legalDocumentParams('fr');
}

export async function generateMetadata({
  params,
}: PageProps): Promise<Metadata> {
  return legalDocumentMetadata('fr', (await params).document);
}

export default async function Page({ params }: PageProps) {
  return <LegalDocumentPage locale="fr" slug={(await params).document} />;
}
