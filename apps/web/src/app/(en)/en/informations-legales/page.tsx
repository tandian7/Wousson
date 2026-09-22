import { LegalIndexPage, legalMetadata } from '@/views/legal';

export const metadata = legalMetadata('en');

export default function Page() {
  return <LegalIndexPage locale="en" />;
}
