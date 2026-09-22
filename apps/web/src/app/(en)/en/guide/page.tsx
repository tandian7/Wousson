import { GuidePage, guideMetadata } from '@/views/guide';

export const metadata = guideMetadata('en');

export default function Page() {
  return <GuidePage locale="en" />;
}
