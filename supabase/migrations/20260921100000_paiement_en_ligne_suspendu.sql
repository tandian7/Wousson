-- Le paiement en ligne est suspendu, pas retire.
--
-- Ni contrat marchand Orange Money, ni compte Stripe ou PayPal verifie : les
-- fonctions `payments-checkout` et les trois webhooks ne sont pas deployees.
-- Proposer les trois fournisseurs menait chaque bouton a une erreur, sur
-- l'ecran ou le client venait justement payer.
--
-- Rien n'est supprime. Le rail (ADR-018, ADR-019) reste en base ; le rouvrir
-- tient en un `update ... set is_client_selectable = true`, une fois les
-- fonctions deployees et les secrets poses. D'ici la, un reglement se recoit
-- de la main a la main et s'inscrit par `set_subscription`.

update public.payment_providers
set is_client_selectable = false
where code in ('orange_money', 'paypal', 'stripe');


-- Le message d'abonnement echu dit qui peut agir.
--
-- Le premier a le lire est souvent le gestionnaire, au moment ou sa saisie
-- echoue. Il ne paie pas l'abonnement : il doit savoir a qui s'adresser.
create or replace function app.require_active_subscription()
returns trigger
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_org uuid := coalesce(new.organization_id, old.organization_id);
begin
  -- PAS DE CONTOURNEMENT POUR LA PLATEFORME (ADR-004).
  if app.organization_write_locked(v_org) then
    raise exception
      'abonnement echu : la saisie est suspendue, vos donnees restent consultables. Le responsable de l organisation peut le renouveler'
      using errcode = '42501';
  end if;

  return new;
end;
$fn$;
