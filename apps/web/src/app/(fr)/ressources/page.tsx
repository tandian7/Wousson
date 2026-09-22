import { ResourcesPage, resourcesMetadata } from '@/views/resources';

export const metadata = resourcesMetadata('fr');

export default function Page() {
  return <ResourcesPage locale="fr" />;
}
