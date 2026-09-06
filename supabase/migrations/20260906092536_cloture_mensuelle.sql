-- =====================================================================
-- La cloture mensuelle fige la periode, pas le statut (ADR-016)
--
-- CE QUI FIGEAIT UNE ECRITURE ETAIT SON STATUT. `expenses_update`,
-- `sales_update` et `payments_update` exigeaient `status = 'draft'` :
-- une ligne confirmee devenait immuable pour toujours. Le gestionnaire
-- confirme lui-meme -- il detient `finance.create` ET `finance.approve` --
-- donc il se retirait le droit de se corriger d'un geste qu'il faisait
-- seul. Une faute de frappe coutait une contre-ecriture.
--
-- CE QUI FIGE UNE ECRITURE DEVIENT LA CLOTURE DE SA PERIODE, prononcee
-- par le responsable, ferme par ferme et mois par mois. Tant que le mois
-- est ouvert, le gestionnaire corrige et annule. Une fois clos, plus
-- personne n'y ecrit.
--
-- LA CLOTURE FERME LES SIX TABLES DATEES, pas les trois financieres.
-- `production_cost_by_period` divise les depenses du mois par les
-- alveoles PRODUITES le meme mois : verrouiller la finance en laissant
-- `egg_collections` ouverte ferait bouger le cout de production d'un mois
-- deja valide. Un bilan qui bouge apres avoir ete arrete n'est pas un
-- bilan.
-- =====================================================================


-- ---------------------------------------------------------------------
-- period_closures
--
-- L'ABSENCE DE LIGNE VAUT MOIS OUVERT. On ne pre-cree rien : pre-creer un
-- mois par ferme reviendrait a stocker une periode vide, ce que l'ADR-010
-- refuse deja pour les agregats.
--
-- AUCUN TOTAL N'EST FIGE ICI. Puisque plus rien ne peut etre ecrit dans
-- le mois, l'agregat se recalcule a l'identique pour toujours ; un total
-- stocke serait un second exemplaire du meme chiffre, avec la seule
-- propriete de pouvoir diverger (ADR-003).
-- ---------------------------------------------------------------------
create table public.period_closures (
  id              uuid primary key default gen_random_uuid(),
  organization_id uuid not null,
  farm_id         uuid not null,
  period_month    date not null,
  closed_at       timestamptz not null default now(),
  closed_by       uuid references auth.users (id),
  note            text,

  constraint period_closures_farm_fkey
    foreign key (farm_id, organization_id)
    references public.farms (id, organization_id) on delete cascade,

  constraint period_closures_month_is_first_day
    check (extract(day from period_month) = 1),

  constraint period_closures_unique
    unique (organization_id, farm_id, period_month)
);

alter table public.period_closures enable row level security;
alter table public.period_closures force row level security;

-- La contrainte unique mene par `organization_id` ; le declencheur, lui,
-- interroge la ferme et le mois.
create index period_closures_farm_month_idx
  on public.period_closures (farm_id, period_month);

comment on table public.period_closures is
  'Mois arrete par le responsable pour une ferme. Une ligne = un mois '
  'clos ; son absence vaut mois ouvert. Aucune reouverture (ADR-016).';
comment on column public.period_closures.period_month is
  'Premier jour du mois clos.';


-- ---------------------------------------------------------------------
-- Lecture : les trois roles clients
--
-- L'agent terrain est concerne par le verrou -- une collecte oubliee dans
-- un mois clos ne rentre plus -- donc son ecran doit pouvoir le lui dire
-- avant que le serveur ne refuse. Savoir quels mois sont clos n'est pas
-- une donnee financiere, c'est l'etat du calendrier.
--
-- Aucune policy d'ecriture : `close_period` est le seul chemin.
-- ---------------------------------------------------------------------
create policy period_closures_select on public.period_closures
  for select to authenticated
  using (app.has_farm_access(farm_id));

revoke insert, update, delete on public.period_closures from authenticated;

create trigger period_closures_audit
  after insert or update or delete on public.period_closures
  for each row execute function app.record_audit();


-- ---------------------------------------------------------------------
-- La regle, en un seul endroit
-- ---------------------------------------------------------------------
create or replace function app.period_is_closed(
  p_farm_id uuid,
  p_day     date
)
returns boolean
language sql
stable
security definer
set search_path = ''
as $fn$
  select exists (
    select 1
    from public.period_closures pc
    where pc.farm_id = p_farm_id
      and pc.period_month = date_trunc('month', p_day)::date
  );
$fn$;

comment on function app.period_is_closed(uuid, date) is
  'Vrai si le mois de cette date est clos pour cette ferme.';

-- Aucun droit au client : il lit `period_closures` par sa policy de
-- lecture, ce qui lui donne la meme reponse et le mois de la cloture avec.
revoke all on function app.period_is_closed(uuid, date)
  from public, anon, authenticated;


create or replace function app.assert_period_open(
  p_farm_id uuid,
  p_day     date
)
returns void
language plpgsql
stable
security definer
set search_path = ''
as $fn$
begin
  if p_farm_id is null or p_day is null then
    return;
  end if;

  -- LA SUPPRESSION DEFINITIVE PASSE OUTRE, ET ELLE SEULE.
  -- `app.purge_farm_contents` relabellise les transferts entrants de la
  -- ferme qui disparait, y compris dans un mois clos de la ferme qui
  -- reste. Sans cette sortie, supprimer une ferme echouerait des qu'une
  -- autre a clos un mois.
  --
  -- Ce n'est pas une breche : l'ADR-004 refuse a la plateforme tout acces
  -- RLS aux donnees d'exploitation, et aucune policy ne lui ouvre ces six
  -- tables. Elle n'atteint ces lignes que par les fonctions de
  -- suppression, deja reservees.
  if app.is_platform_admin() then
    return;
  end if;

  if app.period_is_closed(p_farm_id, p_day) then
    raise exception
      'periode close : % est cloture pour cette ferme, plus aucune saisie '
      'ni correction n''y entre',
      to_char(p_day, 'MM/YYYY')
      using errcode = '22023';
  end if;
end;
$fn$;

comment on function app.assert_period_open(uuid, date) is
  'Refuse une ecriture datee dans un mois clos. La suppression definitive '
  'de la plateforme passe outre.';

revoke all on function app.assert_period_open(uuid, date)
  from public, anon, authenticated;


-- ---------------------------------------------------------------------
-- Les cinq tables qui portent leur ferme
--
-- Sur `update`, l'ANCIENNE ligne compte autant que la nouvelle : sans
-- cela, une ecriture d'un mois clos se deplacerait vers un mois ouvert,
-- ou l'inverse. Un `delete` n'est pas couvert -- ces tables n'ont aucune
-- policy de suppression, et la purge de la plateforme doit rester
-- possible.
-- ---------------------------------------------------------------------
create or replace function app.enforce_period_open()
returns trigger
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_new jsonb := to_jsonb(new);
  v_old jsonb;
begin
  perform app.assert_period_open(
    (v_new ->> 'farm_id')::uuid,
    (v_new ->> tg_argv[0])::date
  );

  if tg_op = 'UPDATE' then
    v_old := to_jsonb(old);
    perform app.assert_period_open(
      (v_old ->> 'farm_id')::uuid,
      (v_old ->> tg_argv[0])::date
    );
  end if;

  return new;
end;
$fn$;

comment on function app.enforce_period_open() is
  'Declencheur generique : refuse une ecriture dans un mois clos. La '
  'colonne de date est passee en argument.';

revoke all on function app.enforce_period_open()
  from public, anon, authenticated;


-- Les paiements ne portent pas de `farm_id` : leur ferme se lit sur leur
-- vente, comme le fait deja `payments_select`.
create or replace function app.enforce_payment_period_open()
returns trigger
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_farm uuid;
begin
  select s.farm_id into v_farm
  from public.sales s
  where s.id = new.sale_id;

  perform app.assert_period_open(v_farm, new.paid_on);

  if tg_op = 'UPDATE' then
    if old.sale_id is distinct from new.sale_id then
      select s.farm_id into v_farm
      from public.sales s
      where s.id = old.sale_id;
    end if;

    perform app.assert_period_open(v_farm, old.paid_on);
  end if;

  return new;
end;
$fn$;

comment on function app.enforce_payment_period_open() is
  'Meme regle que app.enforce_period_open, pour la table qui tient sa '
  'ferme de sa vente.';

revoke all on function app.enforce_payment_period_open()
  from public, anon, authenticated;


create trigger egg_collections_period_closed
  before insert or update on public.egg_collections
  for each row execute function app.enforce_period_open('collection_date');

create trigger livestock_events_period_closed
  before insert or update on public.livestock_events
  for each row execute function app.enforce_period_open('occurred_on');

create trigger inventory_movements_period_closed
  before insert or update on public.inventory_movements
  for each row execute function app.enforce_period_open('occurred_on');

create trigger expenses_period_closed
  before insert or update on public.expenses
  for each row execute function app.enforce_period_open('incurred_on');

create trigger sales_period_closed
  before insert or update on public.sales
  for each row execute function app.enforce_period_open('occurred_on');

create trigger payments_period_closed
  before insert or update on public.payments
  for each row execute function app.enforce_payment_period_open();


-- ---------------------------------------------------------------------
-- Le statut cesse de porter le verrou
--
-- `reversed` reste immuable, et c'est la seule exception : une ecriture
-- contre-passee a une contrepartie qui la designe par
-- `reverses_sale_id` / `reverses_expense_id`. En changer le montant
-- laisserait les deux moities d'une correction se contredire.
--
-- LE PERIMETRE DE ROLE NE BOUGE PAS : `farm_operator` seul, comme la
-- migration `separer_les_roles` l'a pose. Le responsable lit les
-- finances, il ne les ecrit pas -- ce qui lui revient ici est la cloture,
-- et elle passe par `close_period`.
-- ---------------------------------------------------------------------
drop policy if exists expenses_update on public.expenses;

create policy expenses_update on public.expenses
  for update to authenticated
  using (
    status <> 'reversed'
    and app.has_farm_access(farm_id)
    and app.has_org_role(
      organization_id,
      array['farm_operator']::public.org_role[]
    )
  )
  with check (
    app.has_farm_access(farm_id)
    and app.has_org_role(
      organization_id,
      array['farm_operator']::public.org_role[]
    )
  );

comment on policy expenses_update on public.expenses is
  'Modifiable tant que le mois est ouvert (ADR-016). Une contre-passee ne '
  'l''est plus : sa contrepartie en depend.';


drop policy if exists sales_update on public.sales;

create policy sales_update on public.sales
  for update to authenticated
  using (
    status <> 'reversed'
    and app.has_farm_access(farm_id)
    and app.has_org_role(
      organization_id,
      array['farm_operator']::public.org_role[]
    )
  )
  with check (
    app.has_farm_access(farm_id)
    and app.has_org_role(
      organization_id,
      array['farm_operator']::public.org_role[]
    )
  );

comment on policy sales_update on public.sales is
  'Modifiable tant que le mois est ouvert (ADR-016). Une contre-passee ne '
  'l''est plus : sa contrepartie en depend.';


drop policy if exists payments_update on public.payments;

create policy payments_update on public.payments
  for update to authenticated
  using (
    status <> 'reversed'
    and app.has_org_role(
      organization_id,
      array['farm_operator']::public.org_role[]
    )
    and exists (
      select 1
      from public.sales s
      where s.id = payments.sale_id
        and app.has_farm_access(s.farm_id)
    )
  )
  with check (
    app.has_org_role(
      organization_id,
      array['farm_operator']::public.org_role[]
    )
    and exists (
      select 1
      from public.sales s
      where s.id = payments.sale_id
        and app.has_farm_access(s.farm_id)
    )
  );

comment on policy payments_update on public.payments is
  'Modifiable tant que le mois est ouvert (ADR-016). Une contre-passee ne '
  'l''est plus, et la ferme se lit sur la vente.';


-- ---------------------------------------------------------------------
-- Une vente ne descend pas sous ce qu'elle a deja encaisse
--
-- `payments_within_sale_total` interdisait qu'un reglement depasse sa
-- vente. Il suffisait tant que la vente confirmee etait immuable : le
-- total ne pouvait plus bouger sous les reglements. Il ne suffit plus.
--
-- Sans cette garde, corriger une vente de 3 000 000 a 1 000 000 alors que
-- 2 000 000 sont encaisses produit une creance negative que rien ne
-- signale, et l'annuler detache l'argent recu de toute vente comptee --
-- `sale_balances` ne retient que les ventes confirmees.
--
-- `after` : `total_amount` est une colonne generee, donc calculee APRES
-- les declencheurs `before`. La lire trop tot donnerait l'ancien total.
-- ---------------------------------------------------------------------
create or replace function app.guard_sale_covers_payments()
returns trigger
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_regle numeric(16, 2);
begin
  select coalesce(sum(p.amount), 0)
    into v_regle
  from public.payments p
  where p.sale_id = new.id
    and p.status = 'confirmed';

  if v_regle = 0 then
    return null;
  end if;

  if new.status <> 'confirmed' then
    raise exception
      'cette vente porte % deja encaisse : contre-passer les reglements '
      'avant de la sortir des comptes',
      v_regle
      using errcode = '23514';
  end if;

  if new.total_amount < v_regle then
    raise exception
      'cette vente tomberait a % alors que % a deja ete encaisse',
      new.total_amount, v_regle
      using errcode = '23514',
            hint = 'contre-passer un reglement avant de baisser le montant';
  end if;

  return null;
end;
$fn$;

comment on function app.guard_sale_covers_payments() is
  'Interdit qu''une vente corrigee passe sous le total deja encaisse, ou '
  'qu''elle sorte des comptes en y laissant des reglements.';

revoke all on function app.guard_sale_covers_payments()
  from public, anon, authenticated;

create trigger sales_cover_payments
  after update on public.sales
  for each row execute function app.guard_sale_covers_payments();


-- ---------------------------------------------------------------------
-- Prononcer la cloture
--
-- Aucun controle d'abonnement : arreter un mois n'est pas une saisie, et
-- couper la cloture pendant une suspension serait une prise d'otage de
-- plus. La lecture n'a jamais ete touchee non plus.
-- ---------------------------------------------------------------------
create or replace function public.close_period(
  p_farm_id uuid,
  p_month   date,
  p_note    text default null
)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $fn$
declare
  v_user     uuid := (select auth.uid());
  v_org      uuid;
  v_month    date := date_trunc('month', p_month)::date;
  v_existing public.period_closures%rowtype;
  v_row      public.period_closures%rowtype;
  v_ouvert   date;
begin
  if v_user is null then
    raise exception 'authentification requise'
      using errcode = '42501';
  end if;

  select f.organization_id into v_org
  from public.farms f
  where f.id = p_farm_id;

  -- Meme message qu'un refus de droit : dire « cette ferme n'existe pas »
  -- a qui n'y a pas acces revient a confirmer qu'elle existe ailleurs.
  if v_org is null
     or not app.has_farm_access(p_farm_id)
     or not app.has_org_role(
              v_org, array['farm_manager']::public.org_role[]) then
    raise exception 'reserve au responsable de cette ferme'
      using errcode = '42501';
  end if;

  -- LE MOIS DOIT ETRE REVOLU. Sans cette garde, un responsable qui
  -- cloture le 2 septembre tue son mois en cours -- et comme il n'y a pas
  -- de reouverture, il le tue pour de bon.
  if v_month >= date_trunc('month', current_date)::date then
    raise exception
      'le mois % n''est pas revolu : il se cloture a partir du %',
      to_char(v_month, 'MM/YYYY'),
      to_char((v_month + interval '1 month')::date, 'DD/MM/YYYY')
      using errcode = '22023';
  end if;

  select pc.* into v_existing
  from public.period_closures pc
  where pc.farm_id = p_farm_id
    and pc.period_month = v_month;

  -- IDEMPOTENT. Deux appareils qui cloturent le meme mois obtiennent la
  -- meme reponse, et la seconde n'est pas une erreur.
  if found then
    return jsonb_build_object(
      'period_month', v_existing.period_month,
      'closed_at', v_existing.closed_at,
      'closed_by', v_existing.closed_by,
      'already_closed', true
    );
  end if;

  -- DANS L'ORDRE. Clore septembre en laissant aout ouvert produirait un
  -- verrou en gruyere : le bilan de septembre serait arrete pendant qu'un
  -- mois plus ancien continue de bouger.
  select min(t.mois) into v_ouvert
  from (
    select date_trunc('month', c.collection_date)::date as mois
      from public.egg_collections c where c.farm_id = p_farm_id
    union all
    select date_trunc('month', e.occurred_on)::date
      from public.livestock_events e where e.farm_id = p_farm_id
    union all
    select date_trunc('month', m.occurred_on)::date
      from public.inventory_movements m where m.farm_id = p_farm_id
    union all
    select date_trunc('month', x.incurred_on)::date
      from public.expenses x where x.farm_id = p_farm_id
    union all
    select date_trunc('month', v.occurred_on)::date
      from public.sales v where v.farm_id = p_farm_id
    union all
    select date_trunc('month', pa.paid_on)::date
      from public.payments pa
      join public.sales v2 on v2.id = pa.sale_id
     where v2.farm_id = p_farm_id
  ) t
  where t.mois < v_month
    and not exists (
      select 1
      from public.period_closures pc
      where pc.farm_id = p_farm_id
        and pc.period_month = t.mois
    );

  if v_ouvert is not null then
    raise exception
      'cloturez d''abord % : un mois anterieur porte des donnees et reste '
      'ouvert',
      to_char(v_ouvert, 'MM/YYYY')
      using errcode = '22023';
  end if;

  insert into public.period_closures
    (organization_id, farm_id, period_month, closed_by, note)
  values
    (v_org, p_farm_id, v_month, v_user, nullif(btrim(p_note), ''))
  returning * into v_row;

  return jsonb_build_object(
    'period_month', v_row.period_month,
    'closed_at', v_row.closed_at,
    'closed_by', v_row.closed_by,
    'already_closed', false
  );

exception
  -- Deux appareils exactement simultanes : le second perd la course a
  -- l'insertion, pas la reponse.
  when unique_violation then
    select pc.* into v_existing
    from public.period_closures pc
    where pc.farm_id = p_farm_id
      and pc.period_month = v_month;

    return jsonb_build_object(
      'period_month', v_existing.period_month,
      'closed_at', v_existing.closed_at,
      'closed_by', v_existing.closed_by,
      'already_closed', true
    );
end;
$fn$;

comment on function public.close_period(uuid, date, text) is
  'Arrete un mois revolu pour une ferme. Reserve au responsable, '
  'idempotent, sans reouverture. Une correction ulterieure passe par une '
  'ecriture d''ajustement datee du mois courant (ADR-016).';

revoke all on function public.close_period(uuid, date, text)
  from public, anon;
grant execute on function public.close_period(uuid, date, text)
  to authenticated;
