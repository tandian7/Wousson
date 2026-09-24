-- =====================================================================
-- Ponte se met a jour en direct (ADR-030)
--
-- Realtime ne diffuse que les tables de sa publication. Il applique RLS
-- aux insertions et modifications : une ligne ne part que vers qui peut la
-- lire. Le client n'ecoute pas les effacements, que Realtime ne filtre pas.
-- =====================================================================

do $do$
declare
  v_table text;
begin
  if not exists (select 1 from pg_publication where pubname = 'supabase_realtime') then
    create publication supabase_realtime;
  end if;

  foreach v_table in array array['egg_collections', 'livestock_events'] loop
    if not exists (
      select 1 from pg_publication_tables
       where pubname = 'supabase_realtime'
         and schemaname = 'public'
         and tablename = v_table
    ) then
      execute format(
        'alter publication supabase_realtime add table public.%I', v_table
      );
    end if;
  end loop;
end;
$do$;
