-- =====================================================================
-- Justificatifs : le bucket Storage qui manquait
--
-- La table `public.attachments` existe depuis la migration finance. Elle
-- ne stocke QUE le chemin du fichier : « le fichier vit dans Storage,
-- jamais en base ». Mais le bucket, lui, n'a jamais ete cree.
--
-- Consequence : joindre un justificatif a une depense etait impossible,
-- et la ligne d'attachement aurait pointe vers un fichier inexistant.
--
-- CONVENTION DE CHEMIN, et c'est elle qui porte l'isolation :
--
--   {organization_id}/{expenses|sales}/{entity_id}/{uuid}-{nom du fichier}
--
-- Le PREMIER segment est l'organisation. Les politiques ci-dessous ne
-- comparent que lui : un fichier depose ailleurs que sous son organisation
-- est refuse a l'ecriture, et invisible a la lecture.
--
-- Un chemin est plus fragile qu'une cle etrangere -- il n'y a pas de
-- contrainte referentielle sur un nom d'objet. C'est pourquoi la
-- verification porte sur `app.is_org_member`, la meme fonction que les
-- tables metier : si l'appartenance change, l'acces au fichier change
-- avec elle, sans qu'on ait rien a resynchroniser.
-- =====================================================================

-- PRIVE. `public = false` : aucune URL permanente, aucun fichier lisible
-- sans jeton. L'application demande une URL signee et temporaire a chaque
-- consultation. Un justificatif porte un montant, un fournisseur et
-- parfois une signature : le rendre public serait une fuite silencieuse.
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values (
  'justificatifs',
  'justificatifs',
  false,
  -- 10 Mo. Une photo de recu prise au telephone pese 2 a 5 Mo ; au-dela,
  -- c'est une erreur de manipulation, et le refus vaut mieux qu'un envoi
  -- de trente secondes sur une connexion guineenne.
  10485760,
  array['image/jpeg', 'image/png', 'image/webp', 'image/heic', 'application/pdf']
)
on conflict (id) do update
  set public = excluded.public,
      file_size_limit = excluded.file_size_limit,
      allowed_mime_types = excluded.allowed_mime_types;


-- ---------------------------------------------------------------------
-- Lecture : tout membre actif de l'organisation
--
-- Y COMPRIS L'AGENT TERRAIN ? Non. Il n'a pas `finance.read`, et un
-- justificatif est une piece financiere. La politique verifie donc le
-- role, pas seulement l'appartenance.
-- ---------------------------------------------------------------------
create policy justificatifs_select on storage.objects
  for select to authenticated
  using (
    bucket_id = 'justificatifs'
    and app.is_org_member(((storage.foldername(name))[1])::uuid)
    and app.has_org_role(
      ((storage.foldername(name))[1])::uuid,
      array['farm_manager', 'farm_operator']::public.org_role[]
    )
  );


-- ---------------------------------------------------------------------
-- Depot : le gestionnaire, et lui seul
--
-- C'est lui qui tient les comptes (voir la separation des roles de la
-- migration 20260827192410). Le responsable lit ses ecritures, il ne les
-- justifie pas a sa place.
-- ---------------------------------------------------------------------
create policy justificatifs_insert on storage.objects
  for insert to authenticated
  with check (
    bucket_id = 'justificatifs'
    and app.has_org_role(
      ((storage.foldername(name))[1])::uuid,
      array['farm_operator']::public.org_role[]
    )
  );


-- ---------------------------------------------------------------------
-- Ni modification, ni suppression, et c'est delibere
--
-- Un justificatif remplace apres coup laisserait une depense confirmee
-- avec une piece qui ne la justifie plus. La correction passe par une
-- contre-ecriture, comme partout ailleurs (ADR-003).
--
-- L'absence de policy suffit : `storage.objects` est en RLS, donc tout ce
-- qui n'est pas explicitement autorise est refuse.
-- ---------------------------------------------------------------------


-- ---------------------------------------------------------------------
-- Un justificatif appartient a UNE ecriture, et a une seule
--
-- La table autorisait `expense_id` et `sale_id` nuls tous les deux : une
-- piece justificative rattachee a rien, invisible dans les deux ecrans et
-- impossible a retrouver autrement qu'en lisant la table.
-- ---------------------------------------------------------------------
alter table public.attachments
  add constraint attachments_belongs_to_one_entry
    check (
      (expense_id is not null and sale_id is null)
      or (expense_id is null and sale_id is not null)
    );
