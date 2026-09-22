import { FeaturesPage, featuresMetadata } from '@/views/features';

export const metadata = featuresMetadata('fr');

export default function Page() {
  return <FeaturesPage locale="fr" />;
}
