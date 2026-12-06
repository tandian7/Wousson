-- =====================================================================
-- La relance part du téléphone (ADR-050)
--
-- Wousson compose le message, l'utilisateur l'envoie depuis WhatsApp ou
-- ses SMS. La base garde la trace de chaque relance ouverte : qui, quand,
-- quel canal, combien était dû. Elle ne sait pas si le message est parti.
-- =====================================================================

create table public.receivable_reminders (
  id                 uuid primary key default gen_random_uuid(),
  organization_id    uuid not null references public.organizations (id) on delete cascade,
  contact_id         uuid not null,

  channel            text not null check (channel in ('whatsapp', 'sms')),
  -- Calculé par le serveur au moment de la relance, jamais transmis.
  outstanding_amount numeric(16, 2) not null check (outstanding_amount > 0),
  currency           public.currency_code not null,

  operation_id       uuid not null,
  created_at         timestamptz not null default now(),
  created_by         uuid references auth.users (id),

  constraint receivable_reminders_contact_fkey
    foreign key (contact_id, organization_id)
    references public.contacts (id, organization_id),
  constraint receivable_reminders_operation_unique
    unique (organization_id, operation_id)
);

create index receivable_reminders_contact_idx
  on public.receivable_reminders (contact_id, created_at desc);

comment on table public.receivable_reminders is
  'Une ligne par relance ouverte (ADR-050). Ni modifiée ni effacée. Ne prouve pas que le message est parti.';

alter table public.receivable_reminders enable row level security;
alter table public.receivable_reminders force row level security;

-- Lecture seule : l'écriture passe par `record_receivable_reminder`, qui
-- calcule le montant. Les droits par défaut de Supabase ouvrent tout sur
-- une table neuve ; sans policy, update et delete n'auraient touché aucune
-- ligne, sans erreur. On retire le droit pour que la base refuse.
revoke all on public.receivable_reminders from anon, authenticated;
grant select on public.receivable_reminders to authenticated;

create policy receivable_reminders_select on public.receivable_reminders
  for select to authenticated
  using (
    app.has_org_role(
      organization_id,
      array['farm_manager', 'farm_operator']::public.org_role[]
    )
  );

create trigger receivable_reminders_subscription
  before insert on public.receivable_reminders
  for each row execute function app.require_active_subscription();


-- ---------------------------------------------------------------------
-- Relancer un client
--
-- `security definer` pour écrire dans une table sans policy d'insertion.
-- Le montant se lit donc hors RLS : `has_farm_access` remet le filtre des
-- fermes du membre, sinon il réclamerait une dette qu'il ne voit pas.
--
-- Rejouer la même opération rend la relance déjà écrite.
-- ---------------------------------------------------------------------
create or replace function public.record_receivable_reminder(
  p_contact_id   uuid,
  p_channel      text,
  p_operation_id uuid
)
returns table (
  id                 uuid,
  outstanding_amount numeric,
  currency           public.currency_code,
  created_at         timestamptz
)
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_org        uuid;
  v_phone      text;
  v_amount     numeric;
  v_currency   public.currency_code;
  v_currencies integer;
begin
  select c.organization_id, c.phone into v_org, v_phone
  from public.contacts c
  where c.id = p_contact_id;

  if v_org is null
     or not (
       app.has_duty(v_org, 'sales')
       or app.has_org_role(v_org, array['farm_manager']::public.org_role[])
     ) then
    raise exception 'ce geste n’appartient pas à votre rôle' using errcode = '42501';
  end if;

  return query
    select r.id, r.outstanding_amount, r.currency, r.created_at
    from public.receivable_reminders r
    where r.organization_id = v_org and r.operation_id = p_operation_id;
  if found then
    return;
  end if;

  if v_phone is null then
    raise exception 'ajoutez un numéro à la fiche pour relancer ce client'
      using errcode = '22023';
  end if;

  select sum(b.outstanding_amount), min(b.currency), count(distinct b.currency)
    into v_amount, v_currency, v_currencies
  from public.sale_balances b
  where b.contact_id = p_contact_id
    and b.organization_id = v_org
    and b.outstanding_amount > 0
    and app.has_farm_access(b.farm_id);

  if coalesce(v_amount, 0) <= 0 then
    raise exception 'ce client ne doit rien dans vos fermes' using errcode = '22023';
  end if;

  -- La devise se fixe avant le premier montant (ADR-033) : deux devises
  -- ne devraient jamais se croiser. Si cela arrive, on ne les additionne pas.
  if v_currencies > 1 then
    raise exception 'les ventes de ce client sont dans plusieurs devises'
      using errcode = '22023';
  end if;

  return query
    insert into public.receivable_reminders as r
      (organization_id, contact_id, channel, outstanding_amount, currency,
       operation_id, created_by)
    values
      (v_org, p_contact_id, p_channel, v_amount, v_currency,
       p_operation_id, (select auth.uid()))
    returning r.id, r.outstanding_amount, r.currency, r.created_at;
end;
$fn$;

revoke all on function public.record_receivable_reminder(uuid, text, uuid) from public, anon;
grant execute on function public.record_receivable_reminder(uuid, text, uuid) to authenticated;


-- ---------------------------------------------------------------------
-- La fusion emporte aussi les relances
--
-- Sans cela, la clé étrangère retiendrait la fiche absorbée et la fusion
-- échouerait dès qu'un client a été relancé.
-- ---------------------------------------------------------------------
create or replace function public.merge_contacts(
  p_keep_id   uuid,
  p_absorb_id uuid
)
returns void
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_keep   public.contacts%rowtype;
  v_absorb public.contacts%rowtype;
begin
  select * into v_keep from public.contacts where id = p_keep_id for update;
  select * into v_absorb from public.contacts where id = p_absorb_id for update;

  if v_keep.id is null or v_absorb.id is null
     or v_keep.organization_id <> v_absorb.organization_id
     or not app.has_org_role(
       v_keep.organization_id, array['farm_manager']::public.org_role[]) then
    raise exception 'seul le responsable fusionne deux fiches de son organisation'
      using errcode = '42501';
  end if;

  if v_keep.id = v_absorb.id then
    raise exception 'une fiche ne se fusionne pas avec elle-même' using errcode = '22023';
  end if;

  update public.sales set contact_id = v_keep.id where contact_id = v_absorb.id;
  update public.expenses set contact_id = v_keep.id where contact_id = v_absorb.id;
  update public.receivable_reminders set contact_id = v_keep.id where contact_id = v_absorb.id;

  update public.contacts
     set is_customer = v_keep.is_customer or v_absorb.is_customer,
         is_supplier = v_keep.is_supplier or v_absorb.is_supplier,
         phone       = coalesce(v_keep.phone, v_absorb.phone),
         locality    = coalesce(v_keep.locality, v_absorb.locality),
         notes       = nullif(concat_ws(E'\n', v_keep.notes, v_absorb.notes), '')
   where id = v_keep.id;

  delete from public.contacts where id = v_absorb.id;
end;
$fn$;
