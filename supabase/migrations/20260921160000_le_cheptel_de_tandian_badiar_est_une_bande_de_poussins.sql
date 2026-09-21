-- Le cheptel existant de Tandian Badiar Farm est une bande de poussins.
--
-- 20260921140000 a classe tout le cheptel existant en `layer` : une colonne
-- `not null` exige une valeur, et aucune n'etait neutre. Pour la seule ferme
-- de production qui en avait, c'est faux -- l'exploitant l'a confirme. La
-- categorie n'existait pas quand il a saisi : on pose ce qu'il n'avait pas pu
-- dire, on ne reecrit pas un fait.
--
-- Par identifiant, pas par ferme : une saisie faite depuis avec la nouvelle
-- application porte deja une categorie choisie, qu'il ne faut pas retourner.
-- Rien n'est efface : cette ferme ne se purge pas.
--
-- Sur toute autre base, ces lignes n'existent pas et la migration ne fait rien.

do $$
declare
  v_ids constant uuid[] := array[
    'c111bc32-549b-47bc-ad22-792665686440',  -- arrivage de 3490, 28/08/2026
    'c7247661-fbd2-48dc-9c43-b36d88a44d5c',  -- mortalite de 305, 28/08/2026
    '63291d2f-fecf-4ea8-ab26-417f76a7aa6b'   -- mortalite de 2, 15/09/2026
  ]::uuid[];
  v_layers  integer;
  v_updated integer;
begin
  select count(*) into v_layers
    from public.livestock_events
   where id = any (v_ids)
     and farm_id = '9c2249a8-b484-4a8d-a33f-ded25087d051'
     and category = 'layer';

  if v_layers = 0 then
    return;
  end if;

  -- Tout ou rien : la moitie d'une bande en poussins laisserait des
  -- mortalites de poussins sur un effectif de pondeuses.
  if v_layers <> 3 then
    raise exception 'reclassement partiel refusé : % ligne(s) sur 3', v_layers;
  end if;

  update public.livestock_events
     set category = 'chick'
   where id = any (v_ids)
     and category = 'layer';

  get diagnostics v_updated = row_count;
  if v_updated <> 3 then
    raise exception 'reclassement partiel : % ligne(s) sur 3', v_updated;
  end if;
end;
$$;
