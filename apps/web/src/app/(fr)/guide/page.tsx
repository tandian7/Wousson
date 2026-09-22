import { GuidePage, guideMetadata } from '@/views/guide';

export const metadata = guideMetadata('fr');

export default function Page() {
  return <GuidePage locale="fr" />;
}
