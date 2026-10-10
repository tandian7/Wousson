import { BlogPage, blogMetadata } from '@/views/blog';

export const metadata = blogMetadata('en');

export default function Page() {
  return <BlogPage locale="en" />;
}
