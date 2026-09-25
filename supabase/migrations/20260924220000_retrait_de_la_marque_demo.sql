-- =====================================================================
-- La demonstration est retiree, second temps (ADR-031)
--
-- L'application publiee ne lit plus `organizations.is_demo` : la colonne
-- et son index partent, et la console de l'equipe compte de nouveau
-- toutes les organisations, sans filtre.
-- =====================================================================

CREATE OR REPLACE FUNCTION public.platform_organizations()
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_result jsonb;
begin
  if not app.is_platform_admin() then
    raise exception 'réservé à l’équipe plateforme' using errcode = '42501';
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
$function$;

drop index if exists public.organizations_one_demo;
alter table public.organizations drop column if exists is_demo;
