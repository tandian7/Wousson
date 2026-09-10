// Le contrat qu'un fournisseur de paiement doit remplir (ADR-019).
//
// DEUX FONCTIONS, ET RIEN D'AUTRE. Un adaptateur cree une page de paiement
// et lit une charge utile signee. Il ne calcule aucun montant, ne prolonge
// aucun abonnement, n'ecrit dans aucune table : le montant vient de la
// base, et la prolongation est le travail de `settle_subscription_payment`.
//
// Ajouter un quatrieme fournisseur, c'est ce fichier a remplir, une ligne
// dans `payment_providers`, et un dossier `<code>-webhook`. Rien d'autre du
// produit ne change.

/** L'intention telle que la base l'a arretee. Aucun champ ne vient du client. */
export interface CheckoutIntent {
  readonly reference: string;
  readonly amount: number;
  readonly currency: string;
  readonly idempotencyKey: string;
  readonly planLabel: string;
  readonly organizationId: string;
  readonly returnUrl: string;
  readonly cancelUrl: string;
  readonly notifyUrl: string;
}

/** Ce que le fournisseur rend quand il sait heberger un paiement. */
export interface HostedCheckout {
  readonly checkoutUrl: string;
  readonly providerPaymentId: string;
}

/**
 * Ce qu'un evenement de webhook veut dire, une fois traduit.
 *
 * `ignored` n'est pas un echec : les fournisseurs emettent des dizaines de
 * types dont aucun ne concerne l'abonnement. On repond 200 et on passe.
 */
export type Outcome =
  | 'succeeded'
  | 'failed'
  | 'cancelled'
  | 'processing'
  | 'refunded'
  | 'ignored';

export interface WebhookEvent {
  readonly eventId: string | null;
  readonly reference: string | null;
  readonly providerPaymentId: string | null;
  readonly amount: number | null;
  readonly currency: string | null;
  readonly outcome: Outcome;
  readonly reason?: string;
}

/** Resultat de la verification de signature. */
export type Verification = 'ok' | 'invalid' | 'unconfigured';

export interface PaymentProvider {
  /** Doit valoir le `code` de la ligne `payment_providers`. */
  readonly code: string;

  /**
   * Noms des variables d'environnement manquantes pour l'appel SORTANT.
   * Vide signifie que [createCheckout] peut aboutir.
   */
  missingForCheckout(): string[];

  /**
   * Cree une page de paiement, ou rend `null` si ce fournisseur n'en a
   * pas -- un reglement dicte au telephone en est un. Le client voit alors
   * sa reference, et le rail marche sans integration.
   */
  createCheckout(intent: CheckoutIntent): Promise<HostedCheckout | null>;

  /**
   * La requete vient-elle bien du fournisseur ?
   *
   * `unconfigured` doit produire un 503, jamais un passage : le jour d'une
   * erreur de deploiement, un secret absent ouvrirait l'abonnement a
   * quiconque connait l'adresse.
   */
  verify(request: Request, rawBody: string): Promise<Verification>;

  /** Traduit la charge utile en verbe neutre. */
  read(rawBody: string): WebhookEvent;

  /**
   * Le geste sortant que certains fournisseurs exigent ENTRE l accord de
   * l acheteur et le mouvement d argent.
   *
   * PAYPAL EN EST UN : un ordre approuve n est pas un ordre encaisse, et
   * personne d autre que le marchand ne peut le capturer. Sans cet appel,
   * l ordre expire, rien n est debite, et le client croit avoir paye.
   *
   * ELLE NE PROLONGE RIEN. Elle rend l evenement tel qu il faut le
   * consigner ; le reglement reste le fait de l evenement d encaissement,
   * donc d un seul chemin et d un seul index unique.
   *
   * Absente chez qui n en a pas besoin : Stripe encaisse seul, et Orange
   * Money notifie un mouvement deja fait.
   */
  finalize?(event: WebhookEvent): Promise<WebhookEvent>;
}

/** Une variable d'environnement, et son nom si elle manque. */
export function requireEnv(names: string[]): string[] {
  return names.filter((name) => !Deno.env.get(name));
}
