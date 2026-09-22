import { HelpPage, helpMetadata } from '@/views/help';

export const metadata = helpMetadata('en');

export default function Page() {
  return <HelpPage locale="en" />;
}
