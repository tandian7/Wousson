-- =====================================================================
-- Signal d'appartenance a l'equipe plateforme, lisible par le client.
--
-- Le probleme : `app.platform_admins` vit dans le schema prive, donc
-- inatteignable par l'API. C'est voulu, personne ne doit pouvoir lister
-- l'equipe Wousson. Mais l'application n'avait alors AUCUN moyen de
-- savoir que l'utilisateur connecte en fait partie : son interface le
-- traitait comme un compte sans acces.
--
-- La reponse est une fonction qui ne dit qu'une chose, sur une seule
-- personne : « celui qui m'appelle est-il de l'equipe ? »
--
--   * aucun parametre : impossible d'interroger le statut d'un tiers ;
--   * un booleen en retour : aucune donnee ne fuit ;
--   * la liste des administrateurs reste inaccessible.
--
-- Cela ne contredit pas l'ADR-004 : cette fonction n'ouvre aucun acces
-- aux donnees metier. Elle permet seulement a l'interface d'afficher les
-- ecrans d'administration a qui de droit.
-- =====================================================================

create or replace function public.current_user_is_platform_admin()
returns boolean
language sql
stable
security definer
set search_path = ''
as $fn$
  select app.is_platform_admin();
$fn$;

comment on function public.current_user_is_platform_admin() is
  'Vrai si l''appelant appartient a l''equipe plateforme. Ne revele rien '
  'sur les autres comptes et n''ouvre aucun acces aux donnees metier.';

-- `anon` n'a rien a demander : l'appartenance a l'equipe ne se teste que
-- pour un utilisateur authentifie.
revoke all on function public.current_user_is_platform_admin() from public;
revoke all on function public.current_user_is_platform_admin() from anon;
grant execute on function public.current_user_is_platform_admin()
  to authenticated;
