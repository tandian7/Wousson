import { PayPage, payMetadata } from '@/views/pay';

export const metadata = payMetadata('en');

export default function Page() {
  return <PayPage locale="en" />;
}
