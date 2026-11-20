-- =====================================================================
-- Le responsable ouvre ses fermes (ADR-042)
--
-- Le 1er septembre 2026, l'ouverture d'une ferme avait été réservée à
-- l'équipe Wousson. Depuis, le client s'inscrit seul (ADR-023) et
-- l'équipe ne voit plus ses fermes (ADR-026) : la seconde ferme n'avait
-- plus personne pour l'ouvrir. L'essai du 18 novembre l'a cherchée en vain.
--
-- UNE FONCTION, PAS UNE POLICY. `farms_insert` reste réservée à la
-- plateforme : une insertion directe ne vérifierait ni l'abonnement, ni
-- le rejeu, ni l'unicité du nom. La ferme naît vide ; l'écran enchaîne
-- sur la mise en place du cheptel, et une ferme sans pondeuse ne réclame
-- aucune collecte.
-- =====================================================================

alter table public.farms
  add column creation_operation_id uuid unique;

comment on column public.farms.creation_operation_id is
  'Clé de rejeu de create_farm : un double appui ne crée pas deux fermes.';

create or replace function public.create_farm(
  p_organization_id uuid,
  p_name            text,
  p_operation_id    uuid,
  p_location        text default null
)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $fn$
declare
  v_user     uuid := (select auth.uid());
  v_existing public.farms%rowtype;
  v_farm     uuid;
  v_name     text := btrim(coalesce(p_name, ''));
begin
  if v_user is null then
    raise exception 'authentification requise' using errcode = '42501';
  end if;

  if not (
    app.has_org_role(p_organization_id, array['farm_manager'::public.org_role])
    or app.is_platform_admin()
  ) then
    raise exception 'seul le responsable ouvre une ferme' using errcode = '42501';
  end if;

  if p_operation_id is null then
    raise exception 'identifiant d’opération manquant' using errcode = '22023';
  end if;

  select * into v_existing
  from public.farms f
  where f.creation_operation_id = p_operation_id
    and f.organization_id = p_organization_id;

  if found then
    return jsonb_build_object('farm_id', v_existing.id,
                              'farm_name', v_existing.name,
                              'created', false);
  end if;

  if app.organization_write_locked(p_organization_id) then
    raise exception 'abonnement échu : la saisie est suspendue, vos données restent consultables. Le responsable de l’organisation peut le renouveler'
      using errcode = '42501';
  end if;

  if length(v_name) not between 1 and 120 then
    raise exception 'le nom de la ferme est obligatoire' using errcode = '22023';
  end if;

  if exists (
    select 1 from public.farms f
     where f.organization_id = p_organization_id
       and lower(f.name) = lower(v_name)
  ) then
    raise exception 'une ferme porte déjà ce nom dans votre organisation'
      using errcode = '23505';
  end if;

  insert into public.farms (
    organization_id, name, location, timezone, created_by, creation_operation_id
  )
  select p_organization_id, v_name, nullif(btrim(p_location), ''),
         o.timezone, v_user, p_operation_id
  from public.organizations o
  where o.id = p_organization_id
  returning id into v_farm;

  return jsonb_build_object('farm_id', v_farm, 'farm_name', v_name,
                            'created', true);
end;
$fn$;

comment on function public.create_farm(uuid, text, uuid, text) is
  'Le responsable (ou l''équipe plateforme) ouvre une ferme dans son '
  'organisation. Idempotente par p_operation_id (ADR-042).';

revoke all on function public.create_farm(uuid, text, uuid, text) from public, anon;
grant execute on function public.create_farm(uuid, text, uuid, text) to authenticated;
