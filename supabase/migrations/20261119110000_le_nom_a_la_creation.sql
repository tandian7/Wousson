-- =====================================================================
-- Créer son organisation demande aussi son nom
--
-- L'essai du 18 novembre 2026 a ouvert une organisation avec un compte
-- qui avait servi ailleurs : le profil gardait le nom d'une autre
-- personne, et chaque saisie le portait. L'inscription ne demandait
-- jamais de nom. L'écran de création le demande désormais, prérempli
-- avec ce que porte le profil, et le profil prend ce qui est confirmé.
--
-- La fonction existante devient le cœur, dans `app`, hors de l'API. La
-- porte publique vérifie le nom, l'écrit, puis l'appelle : un refus de
-- création annule aussi le changement de nom.
-- =====================================================================

alter function public.create_own_organization(
  text, text, uuid, public.member_duty[])
  rename to create_own_organization_core;

alter function public.create_own_organization_core(
  text, text, uuid, public.member_duty[])
  set schema app;

revoke all on function app.create_own_organization_core(
  text, text, uuid, public.member_duty[])
  from public, anon, authenticated;

create or replace function public.create_own_organization(
  p_name         text,
  p_farm_name    text,
  p_operation_id uuid,
  p_duties       public.member_duty[] default null,
  p_full_name    text default null
)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $fn$
declare
  v_user uuid := (select auth.uid());
begin
  if v_user is null then
    raise exception 'authentification requise' using errcode = '42501';
  end if;

  -- Absent : l'application d'avant ce changement. Le profil reste tel quel.
  if p_full_name is not null then
    if length(btrim(p_full_name)) not between 1 and 200 then
      raise exception 'votre nom est obligatoire' using errcode = '22023';
    end if;

    update public.profiles p
       set full_name = btrim(p_full_name)
     where p.id = v_user
       and p.full_name is distinct from btrim(p_full_name);
  end if;

  return app.create_own_organization_core(
    p_name, p_farm_name, p_operation_id, p_duties);
end;
$fn$;

comment on function public.create_own_organization(
  text, text, uuid, public.member_duty[], text) is
  'Un compte confirmé, sans organisation, crée la sienne (ADR-023) et '
  'confirme le nom qu''il portera sur ses saisies.';

revoke all on function public.create_own_organization(
  text, text, uuid, public.member_duty[], text) from public, anon;
grant execute on function public.create_own_organization(
  text, text, uuid, public.member_duty[], text) to authenticated;
