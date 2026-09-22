import { HelpPage, helpMetadata } from '@/views/help';

export const metadata = helpMetadata('fr');

export default function Page() {
  return <HelpPage locale="fr" />;
}
