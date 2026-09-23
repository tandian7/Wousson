import { PricingPage, pricingMetadata } from '@/views/pricing';

export const metadata = pricingMetadata('fr');

export default function Page() {
  return <PricingPage locale="fr" />;
}
