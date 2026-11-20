-- =====================================================================
-- Le responsable tient sa fiche entreprise (ADR-043)
--
-- Raison sociale, NIF, RCCM, adresse : ces mentions étaient réservées à
-- l'équipe Wousson, qui ne voit plus les fermes de ses clients (ADR-026).
-- Les factures de l'essai du 18 novembre portaient donc « Xxxxx » sans
-- que le client puisse rien y faire.
--
-- CE QUI PROTÉGEAIT LES PIÈCES DÉJÀ ÉMISES TIENT AUTREMENT. Chaque
-- changement passe par `organizations_audit` : l'ancienne et la nouvelle
-- valeur, l'auteur, l'heure. C'est ce journal, pas une interdiction, qui
-- répond à « quel NIF portait la facture de mars ».
-- =====================================================================

create or replace function public.update_legal_identity(
  p_legal_name     text,
  p_legal_form     text,
  p_tax_id         text,
  p_trade_register text,
  p_tax_regime     text,
  p_address        text,
  p_phone          text,
  p_contact_email  text
)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $fn$
declare
  v_user  uuid := (select auth.uid());
  v_org   uuid;
  v_email text := nullif(btrim(coalesce(p_contact_email, '')), '');
  v_phone text := nullif(btrim(coalesce(p_phone, '')), '');
begin
  if v_user is null then
    raise exception 'authentification requise' using errcode = '42501';
  end if;

  select om.organization_id into v_org
  from public.organization_members om
  where om.user_id = v_user
    and om.status = 'active'
    and om.role = 'farm_manager'
  order by om.created_at
  limit 1;

  if v_org is null then
    raise exception 'seul le responsable tient la fiche de l’entreprise'
      using errcode = '42501';
  end if;

  if length(btrim(coalesce(p_legal_name, ''))) > 200
     or length(btrim(coalesce(p_legal_form, ''))) > 60
     or length(btrim(coalesce(p_tax_id, ''))) > 40
     or length(btrim(coalesce(p_trade_register, ''))) > 60
     or length(btrim(coalesce(p_tax_regime, ''))) > 60
     or length(btrim(coalesce(p_address, ''))) > 300 then
    raise exception 'une mention dépasse la longueur permise' using errcode = '22023';
  end if;

  if v_phone is not null and length(v_phone) not between 4 and 32 then
    raise exception 'ce numéro de téléphone n’est pas valide' using errcode = '22023';
  end if;

  if v_email is not null
     and v_email !~ '^[^@[:space:]]+@[^@[:space:]]+[.][^@[:space:]]+$' then
    raise exception 'cette adresse électronique n’est pas valide' using errcode = '22023';
  end if;

  -- Un champ vidé redevient « Xxxxx » sur la pièce suivante : c'est voulu,
  -- la pièce dit ce qui manque plutôt que d'inventer.
  update public.organizations o
     set legal_name     = nullif(btrim(coalesce(p_legal_name, '')), ''),
         legal_form     = nullif(btrim(coalesce(p_legal_form, '')), ''),
         tax_id         = nullif(btrim(coalesce(p_tax_id, '')), ''),
         trade_register = nullif(btrim(coalesce(p_trade_register, '')), ''),
         tax_regime     = nullif(btrim(coalesce(p_tax_regime, '')), ''),
         address        = nullif(btrim(coalesce(p_address, '')), ''),
         phone          = v_phone,
         contact_email  = v_email,
         updated_by     = v_user
   where o.id = v_org;

  return jsonb_build_object('organization_id', v_org);
end;
$fn$;

comment on function public.update_legal_identity(
  text, text, text, text, text, text, text, text) is
  'Le responsable remplit ou corrige les mentions légales de son '
  'organisation. Chaque changement est journalisé (ADR-043).';

revoke all on function public.update_legal_identity(
  text, text, text, text, text, text, text, text) from public, anon;
grant execute on function public.update_legal_identity(
  text, text, text, text, text, text, text, text) to authenticated;
