import { PayPage, payMetadata } from '@/views/pay';

export const metadata = payMetadata('fr');

export default function Page() {
  return <PayPage locale="fr" />;
}
