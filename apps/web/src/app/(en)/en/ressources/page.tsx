import { ResourcesPage, resourcesMetadata } from '@/views/resources';

export const metadata = resourcesMetadata('en');

export default function Page() {
  return <ResourcesPage locale="en" />;
}
