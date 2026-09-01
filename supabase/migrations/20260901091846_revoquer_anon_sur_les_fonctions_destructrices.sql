-- =====================================================================
-- Les quatre fonctions destructrices cessent d'etre appelables par anon
--
-- CONSTAT D'AUDIT (H-1). `delete_farm`, `delete_organization`,
-- `remove_member` et `purge_closed_invitations` accordaient EXECUTE a
-- `anon` -- le role des requetes NON AUTHENTIFIEES, celui que porte la
-- cle publiable embarquee dans le client.
--
-- POURQUOI CE N'ETAIT PAS EXPLOITABLE, et pourquoi il faut le corriger
-- quand meme. Les quatre verifient l'appelant avant d'agir
-- (`app.is_platform_admin`, `app.has_org_role`), et `auth.uid()` est nul
-- pour anon : les quatre refusent, verification faite. C'est donc une
-- defense en profondeur absente, pas une porte ouverte. Mais elle manque
-- precisement sur les quatre fonctions les plus destructrices du produit,
-- et le jour ou l'une gagne un chemin qui autorise apres avoir agi, il
-- n'y a plus rien derriere.
--
-- D'OU VENAIT LE DROIT. Les migrations qui ont cree ces fonctions
-- n'ecrivaient pas de `revoke` : Supabase accorde EXECUTE a `anon`,
-- `authenticated` et `service_role` sur toute fonction nouvelle du schema
-- `public`. Les fonctions ecrites depuis -- `record_farm_transfer`,
-- `set_subscription`, `refresh_notifications` -- portent ce `revoke`, et
-- n'accordent donc rien a anon. Cette migration met les quatre premieres
-- au meme niveau.
--
-- LES GARDES INTERNES RESTENT. Rien n'est retire de leur corps : ce sont
-- deux couches, et on garde les deux.
--
-- SIGNATURES RELEVEES SUR LA BASE avant d'ecrire ces lignes. Un `revoke`
-- portant une signature inexacte echoue, ou pire, ne porte sur rien.
-- =====================================================================

-- On conserve `authenticated` : l'application appelle ces fonctions avec
-- le jeton d'un utilisateur reel, et c'est le corps de la fonction qui
-- decide s'il a le droit. `service_role` et `postgres` restent aussi --
-- le premier pour les Edge Functions, le second parce qu'il est
-- proprietaire.
revoke all on function public.delete_farm(uuid, text)
  from public, anon;

revoke all on function public.delete_organization(uuid, text)
  from public, anon;

revoke all on function public.remove_member(uuid)
  from public, anon;

revoke all on function public.purge_closed_invitations()
  from public, anon;
