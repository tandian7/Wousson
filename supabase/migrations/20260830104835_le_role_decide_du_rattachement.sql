-- =====================================================================
-- Le role decide du rattachement : la ferme pour qui y travaille
--
-- LA REGLE PRODUIT :
--
--   field_agent     travaille DANS une ferme    -> rattachement obligatoire
--   farm_operator   travaille DANS une ferme    -> rattachement obligatoire
--   farm_manager    arbitre ENTRE ses fermes    -> niveau organisation
--
-- POURQUOI C'EST UNE REGLE DE DONNEES, ET PAS UN CONFORT D'INTERFACE.
--
-- Le perimetre d'un agent EST une ferme : `app.current_user_farm_ids()`
-- lit `farm_members`. Sans rattachement, cette liste est vide, RLS ne lui
-- accorde aucune ligne, et il ouvre un produit entierement vide sans
-- comprendre pourquoi. Ce n'est pas un refus lisible -- c'est un silence.
--
-- L'interface demande deja la ferme a l'invitation. Elle ne peut pas le
-- GARANTIR : `CLAUDE.md` interdit de traiter le frontend comme une couche
-- de securite, et un appel direct a `create_invitation` passerait sans
-- elle. La verification vit donc ici.
--
-- CE QUI EST VERIFIE, ET CE QUI NE L'EST PAS.
--
-- On verifie l'INVITATION, pas la table `organization_members`. Une
-- contrainte sur l'appartenance elle-meme casserait l'ordre des ecritures :
-- `accept_invitation` cree d'abord le membre, puis sa ligne `farm_members`.
-- Les deux existent dans la meme transaction, mais pas au meme instant.
--
-- Verifier a l'invitation attrape le probleme la ou il nait -- au moment ou
-- quelqu'un decide d'ajouter une personne a l'equipe -- et laisse le reste
-- du schema tranquille.
--
-- LE RESPONSABLE NE PEUT PAS ETRE RATTACHE non plus. Lui donner une ferme
-- restreindrait `current_user_farm_ids()` a celle-la, et il perdrait la
-- lecture de ses autres fermes : le rattachement le DIMINUERAIT au lieu de
-- l'informer.
-- =====================================================================

create or replace function app.guard_invitation_scope()
returns trigger
language plpgsql
set search_path = ''
as $fn$
begin
  if new.role in ('field_agent', 'farm_operator') and new.farm_id is null then
    raise exception
      'un % doit etre rattache a une ferme', new.role
      using errcode = 'check_violation',
            hint = 'Choisissez la ferme de rattachement avant d''inviter.';
  end if;

  if new.role = 'farm_manager' and new.farm_id is not null then
    raise exception
      'un responsable couvre toute l''organisation, pas une ferme'
      using errcode = 'check_violation',
            hint = 'Laissez la ferme vide pour un responsable.';
  end if;

  return new;
end;
$fn$;

comment on function app.guard_invitation_scope() is
  'Le role decide du rattachement : ferme obligatoire pour l''agent et le '
  'gestionnaire, interdite pour le responsable.';

drop trigger if exists invitations_scope_guard on public.invitations;
create trigger invitations_scope_guard
  before insert or update of role, farm_id on public.invitations
  for each row execute function app.guard_invitation_scope();
