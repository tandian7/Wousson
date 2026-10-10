import type { Metadata } from 'next';

import {
  BlogArticlePage,
  blogArticleMetadata,
  blogArticleParams,
} from '@/views/blog';

type PageProps = { params: Promise<{ article: string }> };

export function generateStaticParams() {
  return blogArticleParams('fr');
}

export async function generateMetadata({
  params,
}: PageProps): Promise<Metadata> {
  return blogArticleMetadata('fr', (await params).article);
}

export default async function Page({ params }: PageProps) {
  return <BlogArticlePage locale="fr" slug={(await params).article} />;
}
