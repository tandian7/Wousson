'use client';

import { useEffect, useState } from 'react';

import { ActionLink } from '@/components/ui';
import type { PageTexts } from '@/content/pages';

type Paddle = {
  Environment: { set: (environment: string) => void };
  Initialize: (options: {
    token: string;
    eventCallback: (event: { name?: string }) => void;
    checkout: {
      settings: { displayMode: string; variant: string; locale: string };
    };
  }) => void;
  Checkout: { open: (options: { transactionId: string }) => void };
};

declare global {
  interface Window {
    Paddle?: Paddle;
  }
}

const SCRIPT_URL = 'https://cdn.paddle.com/paddle/v2/paddle.js';

/** Si la page ne s’ouvre pas d’elle-même, on la demande explicitement. */
const OPEN_FALLBACK_MS = 4000;

type Step = 'loading' | 'missing' | 'unavailable' | 'done';

function loadScript(): Promise<boolean> {
  if (window.Paddle) return Promise.resolve(true);
  return new Promise((resolve) => {
    const script = document.createElement('script');
    script.src = SCRIPT_URL;
    script.async = true;
    script.onload = () => resolve(true);
    script.onerror = () => resolve(false);
    document.head.appendChild(script);
  });
}

/**
 * Ouvre le paiement de la transaction que `_ptxn` désigne.
 *
 * TOUT SE PASSE DANS LE NAVIGATEUR : le site est un export statique. Le
 * jeton est le jeton client PUBLIC de Paddle, posé à la construction
 * (`NEXT_PUBLIC_PADDLE_CLIENT_TOKEN`) ; son préfixe `test_` ou `live_`
 * dit l’environnement. Aucune clé, aucun montant : la transaction a été
 * créée par le serveur.
 *
 * LA PAGE NE DIT JAMAIS « PAYÉ ». Elle renvoie vers l’application, où la
 * confirmation vient du serveur.
 */
export function PayCheckout({
  texts,
  locale,
  appUrl,
}: {
  texts: PageTexts['pay'];
  locale: 'fr' | 'en';
  appUrl: string;
}) {
  const [step, setStep] = useState<Step>('loading');

  useEffect(() => {
    const transactionId = new URLSearchParams(window.location.search).get(
      '_ptxn',
    );
    const token = process.env.NEXT_PUBLIC_PADDLE_CLIENT_TOKEN ?? '';
    const environment = token.startsWith('live_')
      ? 'production'
      : token.startsWith('test_')
        ? 'sandbox'
        : null;

    if (!transactionId) {
      setStep('missing');
      return;
    }
    if (!environment) {
      setStep('unavailable');
      return;
    }

    let cancelled = false;
    let timer: ReturnType<typeof setTimeout> | undefined;

    void loadScript().then((loaded) => {
      const paddle = window.Paddle;
      if (cancelled) return;
      if (!loaded || !paddle) {
        setStep('unavailable');
        return;
      }

      let opened = false;
      try {
        if (environment === 'sandbox') paddle.Environment.set('sandbox');
        paddle.Initialize({
          token,
          eventCallback: (event) => {
            if (event.name === 'checkout.loaded') opened = true;
            if (
              event.name === 'checkout.completed' ||
              event.name === 'checkout.closed'
            ) {
              setStep('done');
            }
            if (event.name === 'checkout.error') setStep('unavailable');
          },
          checkout: {
            settings: { displayMode: 'overlay', variant: 'one-page', locale },
          },
        });
        // Paddle.js ouvre seul la transaction de `_ptxn` ; sinon, on la demande.
        timer = setTimeout(() => {
          if (!opened && !cancelled) paddle.Checkout.open({ transactionId });
        }, OPEN_FALLBACK_MS);
      } catch {
        setStep('unavailable');
      }
    });

    return () => {
      cancelled = true;
      if (timer) clearTimeout(timer);
    };
  }, [locale]);

  if (step === 'loading') {
    return <p role="status">{texts.loading}</p>;
  }

  const [title, body] =
    step === 'missing'
      ? [texts.missingTitle, texts.missingBody]
      : step === 'unavailable'
        ? [texts.unavailableTitle, texts.unavailableBody]
        : [texts.doneTitle, texts.doneBody];

  return (
    <div role="status" className="flex max-w-xl flex-col gap-4">
      <h2 className="text-xl font-semibold text-blue-primary">{title}</h2>
      <p className="text-blue-primary/80">{body}</p>
      <div>
        <ActionLink href={`${appUrl}/subscription`} external>
          {texts.openApp}
        </ActionLink>
      </div>
    </div>
  );
}
