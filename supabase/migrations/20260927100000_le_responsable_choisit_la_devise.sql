-- =====================================================================
-- Le responsable choisit la devise (ADR-033)
--
-- CINQ DEVISES, ET LA LISTE EST UNE CONTRAINTE DE COLONNE. En ajouter une
-- passe par une migration, pas par un appel.
--
-- VERROUILLEE AU PREMIER MONTANT. Rien n'est jamais converti : une ferme
-- qui changerait de devise en cours de route aurait des depenses dans
-- l'une et des ventes dans l'autre, et une marge fausse sans que rien ne
-- le dise.
--
-- UN MONTANT NOUVEAU EST DANS LA DEVISE DE L'ORGANISATION. Le declencheur
-- lit l'organisation en `for share`, le changement la prend en
-- `for update` : une saisie faite avec l'ancienne devise, restee en
-- memoire sur un autre appareil, attend puis se voit refusee.
-- Les reglements n'en ont pas besoin : leur cle etrangere les lie deja a
-- la devise de leur vente.
-- =====================================================================

alter table public.organizations
  add constraint organizations_default_currency_supported
  check (default_currency in ('GNF', 'XOF', 'XAF', 'EUR', 'USD'));


create or replace function app.organization_has_amounts(p_org uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $fn$
  select exists (select 1 from public.expenses e where e.organization_id = p_org)
      or exists (select 1 from public.sales s where s.organization_id = p_org)
      or exists (select 1 from public.payments p where p.organization_id = p_org)
      or exists (
           select 1 from public.inventory_movements m
            where m.organization_id = p_org
              and m.currency is not null
         );
$fn$;

revoke all on function app.organization_has_amounts(uuid) from public, anon, authenticated;


create or replace function public.set_organization_currency(
  p_currency public.currency_code
)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $fn$
declare
  v_user uuid := (select auth.uid());
  v_org  uuid;
  v_row  public.organizations%rowtype;
begin
  if v_user is null then
    raise exception 'authentification requise'
      using errcode = '42501';
  end if;

  select om.organization_id
    into v_org
  from public.organization_members om
  where om.user_id = v_user
    and om.status = 'active'
    and om.role = 'farm_manager'
  order by om.created_at
  limit 1;

  if v_org is null then
    raise exception 'réservé au responsable de l’organisation'
      using errcode = '42501';
  end if;

  select * into v_row
  from public.organizations o
  where o.id = v_org
  for update;

  -- La meme devise une seconde fois ne change rien, verrou ou non.
  if v_row.default_currency = p_currency then
    return jsonb_build_object('currency', v_row.default_currency);
  end if;

  if app.organization_has_amounts(v_org) then
    raise exception 'la devise ne se change plus : des montants sont déjà enregistrés en %',
      v_row.default_currency
      using errcode = '23514';
  end if;

  update public.organizations o
     set default_currency = p_currency
   where o.id = v_org
  returning * into v_row;

  return jsonb_build_object('currency', v_row.default_currency);
end;
$fn$;

comment on function public.set_organization_currency(public.currency_code) is
  'Devise de l''organisation de l''appelant. Reserve au responsable, et '
  'refusee des qu''un montant est enregistre (ADR-033).';

revoke all on function public.set_organization_currency(public.currency_code)
  from public, anon;
grant execute on function public.set_organization_currency(public.currency_code)
  to authenticated;


-- L'ecran eteint le selecteur plutot que de laisser choisir ce qui sera
-- refuse. Lisible par tout membre actif : le gestionnaire voit aussi
-- pourquoi la devise est ce qu'elle est.
create or replace function public.organization_currency_locked()
returns boolean
language plpgsql
stable
security definer
set search_path = ''
as $fn$
declare
  v_user uuid := (select auth.uid());
  v_org  uuid;
begin
  if v_user is null then
    raise exception 'authentification requise'
      using errcode = '42501';
  end if;

  select om.organization_id
    into v_org
  from public.organization_members om
  where om.user_id = v_user
    and om.status = 'active'
  order by om.created_at
  limit 1;

  if v_org is null then
    raise exception 'aucune organisation active'
      using errcode = '42501';
  end if;

  return app.organization_has_amounts(v_org);
end;
$fn$;

revoke all on function public.organization_currency_locked() from public, anon;
grant execute on function public.organization_currency_locked() to authenticated;


create or replace function app.assert_organization_currency()
returns trigger
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_currency text;
begin
  if new.currency is null then
    return new;
  end if;

  select o.default_currency
    into v_currency
  from public.organizations o
  where o.id = new.organization_id
  for share;

  -- Organisation introuvable : la cle etrangere le dira.
  if v_currency is not null and v_currency <> new.currency then
    raise exception 'la devise de l’organisation est % : rechargez l’application avant d’enregistrer ce montant',
      v_currency
      using errcode = '23514';
  end if;

  return new;
end;
$fn$;

revoke all on function app.assert_organization_currency() from public, anon, authenticated;

create trigger expenses_currency_of_organization
  before insert or update of currency on public.expenses
  for each row execute function app.assert_organization_currency();

create trigger sales_currency_of_organization
  before insert or update of currency on public.sales
  for each row execute function app.assert_organization_currency();

create trigger inventory_movements_currency_of_organization
  before insert or update of currency on public.inventory_movements
  for each row execute function app.assert_organization_currency();
