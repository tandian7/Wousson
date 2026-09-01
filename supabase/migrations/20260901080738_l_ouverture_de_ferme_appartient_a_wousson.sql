-- =====================================================================
-- Ouvrir une ferme appartient a Wousson, pas au client
--
-- LE DROIT EXISTAIT SANS LE GESTE. `farms.create` etait accorde au
-- responsable et sa policy l'autorisait, mais aucun ecran ne le lui
-- proposait : le TODO qui le reconnaissait attendait qu'on tranche ce
-- qu'une ferme neuve initialise. La decision est prise -- ce ne sera pas
-- le client.
--
-- POURQUOI RETIRER PLUTOT QUE CONSTRUIRE. Une ferme vide fausse les
-- moyennes de l'organisation des sa creation : son effectif vaut zero,
-- son taux de ponte n'existe pas, et les deux entrent dans les totaux.
-- L'ouverture demande donc un premier arrivage dans le meme geste, une
-- devise, un perimetre de membres -- c'est un acte de mise en service,
-- pas un formulaire a deux champs. L'equipe Wousson le fait deja depuis
-- sa console, avec ce qu'il faut autour.
--
-- IL GARDE `farms.update`. Renommer sa ferme, corriger son adresse : ce
-- sont ses affaires. Ce qu'il perd, c'est d'en creer une nouvelle.
-- =====================================================================

drop policy if exists farms_insert on public.farms;

create policy farms_insert on public.farms
  for insert to authenticated
  with check (app.is_platform_admin());

comment on policy farms_insert on public.farms is
  'Seule l''equipe plateforme ouvre une ferme. Une ferme neuve doit etre '
  'mise en service -- effectif de depart, perimetre, membres -- et non '
  'seulement creee.';
