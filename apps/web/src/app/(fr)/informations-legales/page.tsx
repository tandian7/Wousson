import { LegalIndexPage, legalMetadata } from '@/views/legal';

export const metadata = legalMetadata('fr');

export default function Page() {
  return <LegalIndexPage locale="fr" />;
}
