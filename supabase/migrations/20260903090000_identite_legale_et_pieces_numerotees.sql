-- =====================================================================
-- L'identite legale de l'entreprise, et les pieces qu'elle emet
--
-- Une exploitation qui veut etre opposable a sa banque ou a la DGI doit
-- pouvoir sortir trois pieces : la facture d'une vente, le recu d'un
-- encaissement, le bon d'entree ou de sortie d'un mouvement de stock. Les
-- trois portent le meme en-tete -- l'identite de l'emetteur -- et un
-- numero qui ne se repete jamais et ne saute jamais.
--
-- L'EXERCICE EST L'ANNEE CIVILE. L'AUDCIF ne laisse pas le choix, donc
-- aucune colonne ne stocke une date de cloture qui vaudrait toujours le
-- 31 decembre. La numerotation repart au 1er janvier.
--
-- L'IDENTITE RESTE A LA PLATEFORME. `organizations_update` lui est deja
-- reservee : ces champs engagent chaque document deja imprime, et un NIF
-- corrige apres coup rendrait faux tout ce qui est sorti avant.
-- =====================================================================


-- ---------------------------------------------------------------------
-- Identite legale de l'organisation
--
-- Toutes nullables : les organisations existantes n'en ont pas, et une
-- colonne obligatoire bloquerait la premiere ecriture venue. C'est le
-- document qui exige, pas la table -- une facture sans NIF ne s'imprime
-- pas, et l'ecran dit pourquoi.
-- ---------------------------------------------------------------------

alter table public.organizations
  add column if not exists legal_name     text,
  add column if not exists legal_form     text,
  add column if not exists tax_id         text,
  add column if not exists trade_register text,
  add column if not exists tax_regime     text,
  add column if not exists address        text,
  add column if not exists phone          text,
  add column if not exists contact_email  text;

alter table public.organizations
  add constraint organizations_legal_name_length
    check (legal_name is null or length(btrim(legal_name)) between 1 and 200),
  add constraint organizations_legal_form_length
    check (legal_form is null or length(btrim(legal_form)) between 1 and 60),
  add constraint organizations_tax_id_length
    check (tax_id is null or length(btrim(tax_id)) between 1 and 40),
  add constraint organizations_trade_register_length
    check (trade_register is null or length(btrim(trade_register)) between 1 and 60),
  add constraint organizations_tax_regime_length
    check (tax_regime is null or length(btrim(tax_regime)) between 1 and 60),
  add constraint organizations_address_length
    check (address is null or length(btrim(address)) between 1 and 300),
  add constraint organizations_phone_length
    check (phone is null or length(btrim(phone)) between 4 and 32),
  add constraint organizations_contact_email_shape
    check (contact_email is null
           or contact_email ~ '^[^@[:space:]]+@[^@[:space:]]+[.][^@[:space:]]+$');

comment on column public.organizations.legal_name is
  'Raison sociale exacte, telle qu''elle figure au RCCM. `name` reste le '
  'nom d''usage affiche dans l''application.';
comment on column public.organizations.tax_id is
  'Numero d''identification fiscale (NIF). Sans lui, aucune piece emise '
  'n''est opposable a l''administration.';
comment on column public.organizations.trade_register is
  'Numero RCCM.';
comment on column public.organizations.tax_regime is
  'Regime fiscal declare. Texte libre : les intitules varient d''un centre '
  'a l''autre et changent plus vite qu''une migration.';


-- ---------------------------------------------------------------------
-- Numerotation des pieces
-- ---------------------------------------------------------------------

create type public.document_kind as enum (
  'invoice',        -- facture de vente
  'receipt',        -- recu d'encaissement
  'entry_voucher',  -- bon d'entree de stock
  'exit_voucher'    -- bon de sortie de stock
);

-- Le compteur vit dans `app`, hors PostgREST : inatteignable par un appel
-- client quel que soit le jeton presente. Meme raison que
-- `app.platform_admins`.
create table app.document_sequences (
  organization_id uuid not null
                    references public.organizations (id) on delete cascade,
  kind            public.document_kind not null,
  fiscal_year     integer not null check (fiscal_year between 2000 and 2999),
  next_value      integer not null default 1 check (next_value >= 1),

  primary key (organization_id, kind, fiscal_year)
);

alter table app.document_sequences enable row level security;
alter table app.document_sequences force row level security;

comment on table app.document_sequences is
  'Compteur de pieces, par organisation, par nature et par exercice. '
  'Hors schema public, donc hors de portee de l''API cliente.';


-- Rend le numero suivant et consomme le compteur.
--
-- DEUX INSTRUCTIONS PLUTOT QU'UN `on conflict ... returning` : c'est
-- l'`update` qui verrouille la ligne, et donc qui serialise deux ventes
-- confirmees au meme instant depuis deux appareils. Sans ce verrou, les
-- deux liraient le meme compteur et porteraient le meme numero.
create or replace function app.next_document_number(
  p_organization_id uuid,
  p_kind            public.document_kind,
  p_year            integer
)
returns text
language plpgsql
volatile
security definer
set search_path = ''
as $fn$
declare
  v_value  integer;
  v_prefix text;
begin
  insert into app.document_sequences (organization_id, kind, fiscal_year)
  values (p_organization_id, p_kind, p_year)
  on conflict do nothing;

  update app.document_sequences s
     set next_value = s.next_value + 1
   where s.organization_id = p_organization_id
     and s.kind = p_kind
     and s.fiscal_year = p_year
  returning s.next_value - 1 into v_value;

  v_prefix := case p_kind
                when 'invoice'       then 'FA'
                when 'receipt'       then 'RC'
                when 'entry_voucher' then 'BE'
                when 'exit_voucher'  then 'BS'
              end;

  return v_prefix || '-' || p_year::text || '-' || lpad(v_value::text, 6, '0');
end;
$fn$;

comment on function app.next_document_number(uuid, public.document_kind, integer) is
  'Numero suivant pour une organisation, une nature de piece et un '
  'exercice. Serialise par le verrou de ligne du compteur.';

revoke all on function app.next_document_number(uuid, public.document_kind, integer)
  from public;
revoke all on function app.next_document_number(uuid, public.document_kind, integer)
  from anon;
revoke all on function app.next_document_number(uuid, public.document_kind, integer)
  from authenticated;


-- ---------------------------------------------------------------------
-- Les colonnes de numero
--
-- Le format est verifie par contrainte : un numero qui ne ressemble pas a
-- un numero est un bogue, pas une donnee.
-- ---------------------------------------------------------------------

alter table public.sales
  add column if not exists document_number text;

alter table public.sales
  add constraint sales_document_number_format
    check (document_number is null or document_number ~ '^FA-[0-9]{4}-[0-9]{6}$'),
  add constraint sales_document_number_unique
    unique (organization_id, document_number);

comment on column public.sales.document_number is
  'Numero de facture, attribue par le serveur a la confirmation. Jamais '
  'saisi, jamais modifie.';

alter table public.payments
  add column if not exists receipt_number text;

alter table public.payments
  add constraint payments_receipt_number_format
    check (receipt_number is null or receipt_number ~ '^RC-[0-9]{4}-[0-9]{6}$'),
  add constraint payments_receipt_number_unique
    unique (organization_id, receipt_number);

comment on column public.payments.receipt_number is
  'Numero de recu, attribue par le serveur a la confirmation.';

alter table public.inventory_movements
  add column if not exists voucher_number text;

alter table public.inventory_movements
  add constraint inventory_movements_voucher_number_format
    check (voucher_number is null or voucher_number ~ '^B[ES]-[0-9]{4}-[0-9]{6}$'),
  add constraint inventory_movements_voucher_number_unique
    unique (organization_id, voucher_number);

comment on column public.inventory_movements.voucher_number is
  'Bon d''entree (BE) ou de sortie (BS). Attribue a l''ecriture : un '
  'mouvement ne se modifie pas, son bon non plus.';


-- ---------------------------------------------------------------------
-- Reprise de l'existant
--
-- AVANT LES DECLENCHEURS, volontairement. Les pieces deja confirmees
-- recoivent leur numero dans l'ordre ou elles sont nees ; une suite qui
-- commencerait a la prochaine vente laisserait un trou que personne ne
-- saurait expliquer trois ans plus tard.
--
-- L'`update` reveille `bump_version` : c'est voulu, la ligne change
-- vraiment.
-- ---------------------------------------------------------------------

do $reprise$
declare
  r record;
begin
  for r in
    select id, organization_id, occurred_on
      from public.sales
     where status = 'confirmed'
       and document_number is null
     order by organization_id, occurred_on, id
  loop
    update public.sales
       set document_number = app.next_document_number(
             r.organization_id,
             'invoice',
             extract(year from r.occurred_on)::integer)
     where id = r.id;
  end loop;

  for r in
    select id, organization_id, paid_on
      from public.payments
     where status = 'confirmed'
       and receipt_number is null
     order by organization_id, paid_on, id
  loop
    update public.payments
       set receipt_number = app.next_document_number(
             r.organization_id,
             'receipt',
             extract(year from r.paid_on)::integer)
     where id = r.id;
  end loop;

  for r in
    select id, organization_id, occurred_on, movement_type
      from public.inventory_movements
     where voucher_number is null
     order by organization_id, occurred_on, created_at, id
  loop
    update public.inventory_movements
       set voucher_number = app.next_document_number(
             r.organization_id,
             case
               when r.movement_type in ('purchase', 'adjustment_in', 'transfer_in')
                 then 'entry_voucher'::public.document_kind
               else 'exit_voucher'::public.document_kind
             end,
             extract(year from r.occurred_on)::integer)
     where id = r.id;
  end loop;
end;
$reprise$;


-- ---------------------------------------------------------------------
-- Attribution
--
-- LE NUMERO NE VIENT JAMAIS DU CLIENT. Sans ce refus, n'importe quel
-- appel pourrait poser le numero de son choix sur sa propre vente et
-- fabriquer un doublon, ou un trou.
-- ---------------------------------------------------------------------

create or replace function app.assign_sale_document_number()
returns trigger
language plpgsql
security definer
set search_path = ''
as $fn$
begin
  if tg_op = 'INSERT' and new.document_number is not null then
    raise exception 'le numero de facture est attribue par le serveur'
      using errcode = '22023';
  end if;

  if tg_op = 'UPDATE'
     and new.document_number is distinct from old.document_number then
    raise exception 'le numero d''une piece emise ne se modifie pas'
      using errcode = '22023';
  end if;

  if new.status = 'confirmed' and new.document_number is null then
    new.document_number := app.next_document_number(
      new.organization_id,
      'invoice',
      extract(year from new.occurred_on)::integer);
  end if;

  return new;
end;
$fn$;

comment on function app.assign_sale_document_number() is
  'Numerote la facture au passage en `confirmed`. Un brouillon n''a pas de '
  'numero : le lui donner garantirait des trous dans la suite.';

-- `proacl` nul vaut EXECUTE TO PUBLIC : une fonction de declencheur
-- sans revocation serait appelable directement. Le declencheur, lui,
-- n'a pas besoin de ce droit pour la declencher.
revoke all on function app.assign_sale_document_number() from public;
revoke all on function app.assign_sale_document_number() from anon;
revoke all on function app.assign_sale_document_number() from authenticated;

create trigger sales_assign_document_number
  before insert or update on public.sales
  for each row execute function app.assign_sale_document_number();


create or replace function app.assign_payment_receipt_number()
returns trigger
language plpgsql
security definer
set search_path = ''
as $fn$
begin
  if tg_op = 'INSERT' and new.receipt_number is not null then
    raise exception 'le numero de recu est attribue par le serveur'
      using errcode = '22023';
  end if;

  if tg_op = 'UPDATE'
     and new.receipt_number is distinct from old.receipt_number then
    raise exception 'le numero d''une piece emise ne se modifie pas'
      using errcode = '22023';
  end if;

  if new.status = 'confirmed' and new.receipt_number is null then
    new.receipt_number := app.next_document_number(
      new.organization_id,
      'receipt',
      extract(year from new.paid_on)::integer);
  end if;

  return new;
end;
$fn$;

comment on function app.assign_payment_receipt_number() is
  'Numerote le recu de l''encaissement. Un paiement naissant confirme, le '
  'recu existe des l''insertion.';

-- `proacl` nul vaut EXECUTE TO PUBLIC : une fonction de declencheur
-- sans revocation serait appelable directement. Le declencheur, lui,
-- n'a pas besoin de ce droit pour la declencher.
revoke all on function app.assign_payment_receipt_number() from public;
revoke all on function app.assign_payment_receipt_number() from anon;
revoke all on function app.assign_payment_receipt_number() from authenticated;

create trigger payments_assign_receipt_number
  before insert or update on public.payments
  for each row execute function app.assign_payment_receipt_number();


-- Un mouvement de stock ne se met jamais a jour : `inventory_movements`
-- n'a aucune policy `update`. Le declencheur n'a donc qu'un cas.
create or replace function app.assign_movement_voucher_number()
returns trigger
language plpgsql
security definer
set search_path = ''
as $fn$
begin
  if new.voucher_number is not null then
    raise exception 'le numero de bon est attribue par le serveur'
      using errcode = '22023';
  end if;

  new.voucher_number := app.next_document_number(
    new.organization_id,
    case
      when new.movement_type in ('purchase', 'adjustment_in', 'transfer_in')
        then 'entry_voucher'::public.document_kind
      else 'exit_voucher'::public.document_kind
    end,
    extract(year from new.occurred_on)::integer);

  return new;
end;
$fn$;

comment on function app.assign_movement_voucher_number() is
  'Bon d''entree ou de sortie selon le sens du mouvement, qui vient du '
  'type et jamais du signe de la quantite.';

-- `proacl` nul vaut EXECUTE TO PUBLIC : une fonction de declencheur
-- sans revocation serait appelable directement. Le declencheur, lui,
-- n'a pas besoin de ce droit pour la declencher.
revoke all on function app.assign_movement_voucher_number() from public;
revoke all on function app.assign_movement_voucher_number() from anon;
revoke all on function app.assign_movement_voucher_number() from authenticated;

create trigger inventory_movements_assign_voucher_number
  before insert on public.inventory_movements
  for each row execute function app.assign_movement_voucher_number();


-- ---------------------------------------------------------------------
-- La console plateforme voit et corrige l'identite legale
--
-- `platform_organizations()` ne rendait que le nom d'usage. Elle rend
-- desormais de quoi remplir l'en-tete d'une facture -- et de quoi voir,
-- d'un coup d'oeil, quel client n'est pas encore en regle.
-- ---------------------------------------------------------------------

create or replace function public.platform_organizations()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $fn$
declare
  v_result jsonb;
begin
  if not app.is_platform_admin() then
    raise exception 'reserve a l''equipe plateforme' using errcode = '42501';
  end if;

  select coalesce(jsonb_agg(entry order by entry ->> 'name'), '[]'::jsonb)
  into v_result
  from (
    select jsonb_build_object(
             'id', o.id,
             'name', o.name,
             'slug', o.slug,
             'created_at', o.created_at,
             'legal_name', o.legal_name,
             'legal_form', o.legal_form,
             'tax_id', o.tax_id,
             'trade_register', o.trade_register,
             'tax_regime', o.tax_regime,
             'address', o.address,
             'phone', o.phone,
             'contact_email', o.contact_email,
             'farms', (
               select coalesce(
                 jsonb_agg(
                   jsonb_build_object(
                     'id', f.id, 'name', f.name, 'is_active', f.is_active
                   ) order by f.name
                 ), '[]'::jsonb)
               from public.farms f
               where f.organization_id = o.id
             ),
             'members', (
               select coalesce(
                 jsonb_agg(
                   jsonb_build_object(
                     'user_id', m.user_id,
                     'email', pr.email,
                     'full_name', pr.full_name,
                     'role', m.role,
                     'status', m.status,
                     'joined_at', m.created_at
                   ) order by m.created_at
                 ), '[]'::jsonb)
               from public.organization_members m
               left join public.profiles pr on pr.id = m.user_id
               where m.organization_id = o.id
             ),
             'pending_invitations', (
               select count(*)
               from public.invitations i
               where i.organization_id = o.id
                 and i.status = 'pending'
                 and i.expires_at > now()
             )
           ) as entry
    from public.organizations o
  ) rows;

  return v_result;
end;
$fn$;

comment on function public.platform_organizations() is
  'Organisations avec leur identite legale, leurs fermes et leurs membres, '
  'pour la console plateforme. Aucune donnee operationnelle.';

revoke all on function public.platform_organizations() from public;
revoke all on function public.platform_organizations() from anon;
grant execute on function public.platform_organizations() to authenticated;
