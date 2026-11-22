-- =====================================================================
-- Le justificatif suit la dépense (ADR-048)
--
-- Chemin d'un fichier : {organization_id}/{expenses|sales}/{entry_id}/{nom}.
-- La ferme n'y figure pas : elle se retrouve par la dépense ou la vente.
-- =====================================================================


-- ---------------------------------------------------------------------
-- Lecture du chemin
-- ---------------------------------------------------------------------
create or replace function app.uuid_or_null(p_text text)
returns uuid
language sql
immutable
set search_path = ''
as $fn$
  select case
    when p_text ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
      then p_text::uuid
  end;
$fn$;

revoke all on function app.uuid_or_null(text) from public, anon;
grant execute on function app.uuid_or_null(text) to authenticated;


-- ---------------------------------------------------------------------
-- Droits, évalués sur la pièce comptable que désigne le chemin
--
-- `security definer` : la ligne de dépense est lue même si l'appelant ne
-- la voit pas, pour que la réponse soit « non » et pas « introuvable ».
-- Les contrôles d'identité passent par auth.uid(), donc restent ceux de
-- l'appelant.
-- ---------------------------------------------------------------------
create or replace function app.can_read_attachment_entry(
  p_organization_id uuid,
  p_kind            text,
  p_entry_id        uuid
)
returns boolean
language sql
stable
security definer
set search_path = ''
as $fn$
  select coalesce(
    app.has_org_role(
      p_organization_id,
      array['farm_manager', 'farm_operator']::public.org_role[]
    )
    and case p_kind
      when 'expenses' then exists (
        select 1 from public.expenses e
         where e.id = p_entry_id
           and e.organization_id = p_organization_id
           and app.has_farm_access(e.farm_id))
      when 'sales' then exists (
        select 1 from public.sales s
         where s.id = p_entry_id
           and s.organization_id = p_organization_id
           and app.has_farm_access(s.farm_id))
      else false
    end,
    false
  );
$fn$;

create or replace function app.can_write_expense_attachment(
  p_organization_id uuid,
  p_expense_id      uuid
)
returns boolean
language sql
stable
security definer
set search_path = ''
as $fn$
  select coalesce(
    app.has_duty(p_organization_id, 'expenses')
    and exists (
      select 1 from public.expenses e
       where e.id = p_expense_id
         and e.organization_id = p_organization_id
         and app.has_farm_access(e.farm_id)),
    false
  );
$fn$;

-- Un test fait dans la policy du bucket subirait la RLS de l'appelant :
-- une ligne qu'il ne voit pas passerait pour une ligne absente.
create or replace function app.attachment_path_in_use(p_path text)
returns boolean
language sql
stable
security definer
set search_path = ''
as $fn$
  select exists (
    select 1 from public.attachments a where a.storage_path = p_path
  );
$fn$;

revoke all on function app.can_read_attachment_entry(uuid, text, uuid) from public, anon;
revoke all on function app.can_write_expense_attachment(uuid, uuid) from public, anon;
revoke all on function app.attachment_path_in_use(text) from public, anon;
grant execute on function app.can_read_attachment_entry(uuid, text, uuid) to authenticated;
grant execute on function app.can_write_expense_attachment(uuid, uuid) to authenticated;
grant execute on function app.attachment_path_in_use(text) to authenticated;


-- ---------------------------------------------------------------------
-- Bucket
-- ---------------------------------------------------------------------
update storage.buckets
   set file_size_limit = 3145728
 where id = 'justificatifs';

drop policy justificatifs_select on storage.objects;
drop policy justificatifs_insert on storage.objects;

create policy justificatifs_select on storage.objects
  for select to authenticated
  using (
    bucket_id = 'justificatifs'
    and app.can_read_attachment_entry(
      app.uuid_or_null((storage.foldername(name))[1]),
      (storage.foldername(name))[2],
      app.uuid_or_null((storage.foldername(name))[3])
    )
  );

-- Le dépôt sous une vente garde sa règle d'avant : il n'est pas proposé,
-- et sa décision viendra à part.
create policy justificatifs_insert on storage.objects
  for insert to authenticated
  with check (
    bucket_id = 'justificatifs'
    and (
      (
        (storage.foldername(name))[2] = 'expenses'
        and app.can_write_expense_attachment(
          app.uuid_or_null((storage.foldername(name))[1]),
          app.uuid_or_null((storage.foldername(name))[3])
        )
      )
      or (
        (storage.foldername(name))[2] = 'sales'
        and app.has_org_role(
          app.uuid_or_null((storage.foldername(name))[1]),
          array['farm_operator']::public.org_role[]
        )
      )
    )
  );

create policy justificatifs_delete on storage.objects
  for delete to authenticated
  using (
    bucket_id = 'justificatifs'
    and (storage.foldername(name))[2] = 'expenses'
    and app.can_write_expense_attachment(
      app.uuid_or_null((storage.foldername(name))[1]),
      app.uuid_or_null((storage.foldername(name))[3])
    )
    and not app.attachment_path_in_use(name)
  );


-- ---------------------------------------------------------------------
-- Table
-- ---------------------------------------------------------------------
drop policy attachments_select on public.attachments;
drop policy attachments_insert on public.attachments;
drop policy attachments_delete on public.attachments;

create policy attachments_select on public.attachments
  for select to authenticated
  using (
    case
      when expense_id is not null
        then app.can_read_attachment_entry(organization_id, 'expenses', expense_id)
      else app.can_read_attachment_entry(organization_id, 'sales', sale_id)
    end
  );

create policy attachments_insert on public.attachments
  for insert to authenticated
  with check (
    case
      when expense_id is not null
        then app.can_write_expense_attachment(organization_id, expense_id)
      else app.has_org_role(
        organization_id,
        array['farm_manager', 'farm_operator']::public.org_role[]
      )
    end
  );

create policy attachments_delete on public.attachments
  for delete to authenticated
  using (
    case
      when expense_id is not null
        then app.can_write_expense_attachment(organization_id, expense_id)
      else app.has_org_role(
        organization_id,
        array['farm_manager', 'farm_operator']::public.org_role[]
      )
    end
  );

-- `not valid` : les lignes existantes ne sont pas relues. Toute ligne
-- nouvelle ou modifiée doit désigner son organisation et sa pièce.
alter table public.attachments
  add constraint attachments_path_matches_entry
    check (
      storage_path like organization_id::text || '/'
        || case
             when expense_id is not null then 'expenses/' || expense_id::text
             else 'sales/' || sale_id::text
           end
        || '/%'
    ) not valid;


-- ---------------------------------------------------------------------
-- Gardes
--
-- La plateforme et les sessions sans utilisateur passent : la suppression
-- d'une organisation emporte ses pièces en cascade, mois clos compris.
-- ---------------------------------------------------------------------
create or replace function app.guard_attachment_insert()
returns trigger
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_count integer;
begin
  if (select auth.uid()) is null or app.is_platform_admin() then
    return new;
  end if;

  if app.organization_write_locked(new.organization_id) then
    raise exception
      'abonnement échu : la saisie est suspendue, vos données restent consultables. Le responsable de l’organisation peut le renouveler'
      using errcode = '42501';
  end if;

  if new.expense_id is not null then
    -- Le verrou sérialise deux ajouts simultanés sur la même dépense.
    perform 1 from public.expenses e where e.id = new.expense_id for update;

    select count(*) into v_count
      from public.attachments a
     where a.expense_id = new.expense_id;

    if v_count >= 5 then
      raise exception
        'cinq justificatifs au plus par dépense : retirez-en un avant d’en joindre un autre'
        using errcode = '23514';
    end if;
  end if;

  return new;
end;
$fn$;

create or replace function app.guard_attachment_delete()
returns trigger
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_farm uuid;
  v_day  date;
begin
  if (select auth.uid()) is null or app.is_platform_admin() then
    return old;
  end if;

  if app.organization_write_locked(old.organization_id) then
    raise exception
      'abonnement échu : la saisie est suspendue, vos données restent consultables. Le responsable de l’organisation peut le renouveler'
      using errcode = '42501';
  end if;

  if old.expense_id is not null then
    select e.farm_id, e.incurred_on into v_farm, v_day
      from public.expenses e
     where e.id = old.expense_id;

    perform app.assert_period_open(v_farm, v_day);
  end if;

  return old;
end;
$fn$;

revoke all on function app.guard_attachment_insert() from public, anon, authenticated;
revoke all on function app.guard_attachment_delete() from public, anon, authenticated;

create trigger attachments_guard_insert
  before insert on public.attachments
  for each row execute function app.guard_attachment_insert();

create trigger attachments_guard_delete
  before delete on public.attachments
  for each row execute function app.guard_attachment_delete();

create trigger attachments_audit
  after insert or delete on public.attachments
  for each row
  when (auth.uid() is not null and not app.is_platform_admin())
  execute function app.record_audit();
