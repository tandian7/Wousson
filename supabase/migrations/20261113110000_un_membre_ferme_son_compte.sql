-- =====================================================================
-- Un membre ferme son propre compte (ADR-039)
--
-- LA LIGNE DU COMPTE RESTE, et c'est voulu : chaque saisie porte son
-- auteur (`created_by`). Cette fonction retire l'appartenance et vide le
-- profil ; la fonction Edge `delete-account` detruit ensuite l'adresse, le
-- mot de passe et les sessions par une suppression douce de GoTrue.
--
-- LE NOM EST GARDE. « Collecte creee par Mamadou » doit rester lisible :
-- l'ecriture appartient a la ferme, pas a celui qui l'a tapee.
--
-- OUVERTE A `service_role` SEUL, comme `request_organization_deletion` :
-- le mot de passe n'est verifiable que par la fonction Edge.
-- =====================================================================

create or replace function public.close_account(p_user_id uuid)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $fn$
declare
  v_member public.organization_members%rowtype;
  v_managers integer;
  v_name text;
  v_avatar text;
begin
  if exists (select 1 from app.platform_admins pa where pa.user_id = p_user_id) then
    raise exception 'un compte de l’équipe ne se ferme pas depuis l’application'
      using errcode = '42501';
  end if;

  for v_member in
    select * from public.organization_members om
     where om.user_id = p_user_id
     order by om.created_at
  loop
    -- Deux responsables qui partent en meme temps : le second attend ici,
    -- puis compte un seul responsable et se voit refuse.
    perform 1 from public.organizations o
     where o.id = v_member.organization_id
       for update;

    if v_member.role = 'farm_manager' and v_member.status = 'active' then
      select count(*) into v_managers
      from public.organization_members om
      where om.organization_id = v_member.organization_id
        and om.role = 'farm_manager'
        and om.status = 'active';

      if v_managers <= 1 then
        raise exception
          'dernier responsable actif : demandez la suppression de l’organisation, ou nommez d’abord un autre responsable'
          using errcode = '22023';
      end if;
    end if;

    select p.full_name into v_name from public.profiles p where p.id = p_user_id;

    insert into public.audit_log (
      actor_user_id, organization_id, action, entity_type, entity_id,
      before_data
    )
    values (
      p_user_id, v_member.organization_id, 'delete', 'organization_member',
      p_user_id,
      to_jsonb(v_member)
        || jsonb_build_object('full_name', v_name, 'account_closed', true)
    );

    delete from public.farm_members fm
     where fm.user_id = p_user_id
       and fm.organization_id = v_member.organization_id;

    delete from public.organization_members om
     where om.user_id = p_user_id
       and om.organization_id = v_member.organization_id;
  end loop;

  select p.avatar_path into v_avatar from public.profiles p where p.id = p_user_id;

  update public.profiles p
     set phone = null,
         avatar_path = null,
         email = null
   where p.id = p_user_id;

  -- Le chemin de la photo repart : c'est la fonction Edge qui efface
  -- l'objet, PostgreSQL ne le peut pas.
  return jsonb_build_object('user_id', p_user_id, 'avatar_path', v_avatar);
end;
$fn$;

comment on function public.close_account(uuid) is
  'Retire l''appartenance et vide le profil, sauf le nom. Refuse le dernier responsable actif. Reservee a service_role : le mot de passe est verifie par la fonction Edge (ADR-039).';

revoke all on function public.close_account(uuid)
  from public, anon, authenticated;
grant execute on function public.close_account(uuid) to service_role;
