import { FeaturesPage, featuresMetadata } from '@/views/features';

export const metadata = featuresMetadata('en');

export default function Page() {
  return <FeaturesPage locale="en" />;
}
