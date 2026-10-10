import { BlogPage, blogMetadata } from '@/views/blog';

export const metadata = blogMetadata('fr');

export default function Page() {
  return <BlogPage locale="fr" />;
}
