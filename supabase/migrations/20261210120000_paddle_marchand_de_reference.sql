-- Paddle, marchand de référence (ADR-054).
--
-- Additive : une ligne de fournisseur, une règle de grâce unique, et la
-- fonction `has_active_access`, seule source de vérité de l’accès.
--
-- Aucune valeur nouvelle pour `subscription_events.event_type` : les
-- statuts Paddle se rangent dans les cinq existants (`paused` devient
-- `expired`), et les événements journalisés par le webhook sont ceux que
-- la contrainte accepte déjà.

-- =====================================================================
-- Le fournisseur
-- =====================================================================

-- Actif, mais non proposé au client : tant que `payments-checkout` et
-- `paddle-webhook` ne sont pas déployés, un bouton mènerait à une erreur.
-- Le rouvrir tient en `update ... set is_client_selectable = true`.
insert into public.payment_providers
  (code, label, kind, currencies, hosted_checkout, supports_refund,
   supports_provider_subscription, is_client_selectable, is_active, sort_order)
values
  ('paddle', 'Carte bancaire', 'card',
   array['EUR']::public.currency_code[], true, true, true, false, true, 0)
on conflict (code) do nothing;

-- =====================================================================
-- Une seule règle de grâce
-- =====================================================================

-- Un `past_due` a sept jours de grâce après la fin de période, quel que
-- soit son fournisseur : un seul fournisseur, une seule règle. Le reste
-- est inchangé : sans ligne d’abonnement, pas de verrou ; essai échu,
-- `cancelled` et `expired` verrouillent ; un abonnement actif piloté par
-- un fournisseur garde la grâce le temps que le renouvellement arrive.
create or replace function app.organization_write_locked(p_organization_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $fn$
  select exists (
    select 1
    from public.subscriptions s
    where s.organization_id = p_organization_id
      and (
        s.status in ('cancelled', 'expired')
        or (
          s.status in ('trialing', 'active', 'past_due')
          and s.current_period_end is not null
          and s.current_period_end
              + case when s.status = 'past_due'
                       or s.provider_subscription_id is not null
                     then app.provider_grace()
                     else interval '0' end
              <= now()
        )
      )
  );
$fn$;

comment on function app.organization_write_locked(uuid) is
  'Vrai si la saisie est suspendue : abonnement résilié, expiré, ou échu au-delà de la grâce de sept jours accordée à tout impayé. Faux sans abonnement.';

revoke all on function app.organization_write_locked(uuid) from public, anon;

-- =====================================================================
-- has_active_access : la seule source de vérité de l’accès
-- =====================================================================

-- CHOIX POUR LE NON-MEMBRE : la fonction renvoie `false`, sans lever. Pour
-- un appelant qui n’est pas membre actif de l’organisation, la réponse est
-- la même que l’organisation soit saine, échue ou inexistante : rien ne
-- se devine de l’état d’un compte étranger. Le `service_role` (clé
-- serveur, par exemple `whatsapp-webhook`) n’a pas de membre et lit
-- l’état réel.
create or replace function public.has_active_access(p_organization_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $fn$
  select (
           (select auth.role()) = 'service_role'
           or app.is_org_member(p_organization_id)
         )
         and not app.organization_write_locked(p_organization_id);
$fn$;

comment on function public.has_active_access(uuid) is
  'Vrai si l’organisation peut saisir. Faux pour un appelant qui n’en est pas membre actif, sauf service_role. Seule source de vérité : le reste lit app.organization_write_locked.';

revoke all on function public.has_active_access(uuid) from public, anon;
grant execute on function public.has_active_access(uuid) to authenticated, service_role;
