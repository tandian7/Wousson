-- =====================================================================
-- L'accueil se compose, et le choix suit le compte (ADR-035)
--
-- Une ligne par utilisateur et par organisation : l'ordre des cartes, et
-- celles qui sont masquees. Ecrite par `set_home_layout`, lue par RLS.
-- =====================================================================

create table public.home_layouts (
  user_id         uuid not null references auth.users (id) on delete cascade,
  organization_id uuid not null
    references public.organizations (id) on delete cascade,
  card_order      text[] not null default '{}',
  hidden_cards    text[] not null default '{}',
  created_at      timestamptz not null default now(),
  updated_at      timestamptz not null default now(),

  primary key (user_id, organization_id),

  constraint home_layouts_bounded check (
    cardinality(card_order) <= 32 and cardinality(hidden_cards) <= 32
  )
);

comment on table public.home_layouts is
  'Disposition de l accueil choisie par un membre. Une ligne absente vaut '
  'l ordre par defaut.';

alter table public.home_layouts enable row level security;
alter table public.home_layouts force row level security;

create policy home_layouts_select_own
  on public.home_layouts
  for select
  to authenticated
  using (user_id = (select auth.uid()));

grant select on public.home_layouts to authenticated;
revoke insert, update, delete on public.home_layouts from authenticated;


create or replace function public.set_home_layout(
  p_order  text[],
  p_hidden text[]
)
returns void
language plpgsql
volatile
security definer
set search_path = ''
as $fn$
declare
  v_user uuid := (select auth.uid());
  v_org  uuid;
  v_card text;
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

  -- Un nom de carte, pas un texte libre : la ligne ne sert qu'a ranger.
  foreach v_card in array coalesce(p_order, '{}') || coalesce(p_hidden, '{}')
  loop
    if v_card !~ '^[a-z][a-z_]{0,31}$' then
      raise exception 'disposition de l’accueil invalide'
        using errcode = '22023';
    end if;
  end loop;

  if cardinality(coalesce(p_order, '{}')) > 32
     or cardinality(coalesce(p_hidden, '{}')) > 32
     or (select count(distinct c) from unnest(p_order) c)
        <> cardinality(coalesce(p_order, '{}')) then
    raise exception 'disposition de l’accueil invalide'
      using errcode = '22023';
  end if;

  insert into public.home_layouts
    (user_id, organization_id, card_order, hidden_cards)
  values (v_user, v_org, coalesce(p_order, '{}'), coalesce(p_hidden, '{}'))
  on conflict (user_id, organization_id) do update
    set card_order   = excluded.card_order,
        hidden_cards = excluded.hidden_cards,
        updated_at   = now();
end;
$fn$;

comment on function public.set_home_layout(text[], text[]) is
  'Enregistre la disposition de l accueil de l appelant, dans son '
  'organisation active.';

revoke all on function public.set_home_layout(text[], text[])
  from public, anon;
grant execute on function public.set_home_layout(text[], text[])
  to authenticated;
