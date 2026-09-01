-- =====================================================================
-- Photos de profil : le bucket qui manquait
--
-- `profiles.avatar_path` existe depuis la premiere migration et n'a
-- jamais eu de bucket ou pointer. Le champ etait donc toujours nul, et
-- l'ecran affichait une initiale en s'en expliquant.
--
-- PAS DANS `justificatifs`, ET LA RAISON COMPTE. Ce bucket est cloisonne
-- par ORGANISATION : son premier segment de chemin est l'organisation, et
-- ses policies ne comparent que lui. Une photo de profil n'appartient pas
-- a une organisation, elle appartient a une PERSONNE -- qui l'emporte si
-- elle change d'employeur, et dont le visage n'a pas a devenir lisible
-- par un client parce qu'elle y a travaille trois mois.
--
-- CONVENTION DE CHEMIN :
--
--   {user_id}/{uuid}.{extension}
--
-- Le premier segment est le compte. Les policies ne comparent que lui :
-- on ecrit sous son propre identifiant, ou nulle part.
--
-- POURQUOI UN NOM ALEATOIRE ET NON `avatar.jpg`. Une URL signee reste
-- valable le temps de sa signature ; en ecrasant toujours le meme objet,
-- une ancienne URL encore vivante montrerait la nouvelle photo. Un nom
-- neuf a chaque depot rend l'ancienne URL inoffensive -- elle pointe vers
-- un objet supprime.
-- =====================================================================

-- PRIVE, comme le reste. Aucune URL permanente : l'application demande
-- une URL signee et temporaire a chaque affichage. Un visage est une
-- donnee personnelle, pas un logo.
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values (
  'avatars',
  'avatars',
  false,
  -- 2 Mo. Une photo de profil s'affiche dans un cercle de 64 pixels :
  -- au-dela, c'est du telechargement pur, paye par une connexion
  -- guineenne pour un resultat identique.
  2097152,
  array['image/jpeg', 'image/png', 'image/webp', 'image/heic']
)
on conflict (id) do update
  set public = excluded.public,
      file_size_limit = excluded.file_size_limit,
      allowed_mime_types = excluded.allowed_mime_types;


-- ---------------------------------------------------------------------
-- Lecture : soi-meme, et ceux qui partagent une organisation
--
-- LA PHOTO SERT A RECONNAITRE QUELQU'UN DANS UNE LISTE. La reserver a son
-- proprietaire la rendrait inutile : personne ne consulte sa propre photo.
-- `app.shares_organization_with` est la meme fonction qui autorise deja a
-- voir le nom d'un collegue -- si l'appartenance change, l'acces a la
-- photo change avec elle.
-- ---------------------------------------------------------------------
create policy avatars_select on storage.objects
  for select to authenticated
  using (
    bucket_id = 'avatars'
    and (
      ((storage.foldername(name))[1])::uuid = (select auth.uid())
      or app.shares_organization_with(((storage.foldername(name))[1])::uuid)
    )
  );


-- ---------------------------------------------------------------------
-- Depot, remplacement, retrait : soi-meme, et personne d'autre
--
-- MEME REGLE QUE `profiles_update`, qui borne l'ecriture a
-- `id = auth.uid()`. Un responsable change le role d'un membre, jamais son
-- visage.
--
-- LA SUPPRESSION EST OUVERTE ICI, contrairement aux justificatifs. Une
-- piece comptable justifie une ecriture et doit survivre ; une photo de
-- profil ne justifie rien, et quelqu'un qui veut retirer son portrait a le
-- droit de le faire disparaitre, pas seulement de le cacher.
-- ---------------------------------------------------------------------
create policy avatars_insert on storage.objects
  for insert to authenticated
  with check (
    bucket_id = 'avatars'
    and ((storage.foldername(name))[1])::uuid = (select auth.uid())
  );

create policy avatars_update on storage.objects
  for update to authenticated
  using (
    bucket_id = 'avatars'
    and ((storage.foldername(name))[1])::uuid = (select auth.uid())
  )
  with check (
    bucket_id = 'avatars'
    and ((storage.foldername(name))[1])::uuid = (select auth.uid())
  );

create policy avatars_delete on storage.objects
  for delete to authenticated
  using (
    bucket_id = 'avatars'
    and ((storage.foldername(name))[1])::uuid = (select auth.uid())
  );
