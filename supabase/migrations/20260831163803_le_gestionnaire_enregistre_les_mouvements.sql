-- =====================================================================
-- Le gestionnaire enregistre les mouvements de cheptel
--
-- CE QUE LA DOCUMENTATION DISAIT DEJA. `docs/roles-access.md`, section
-- farm_operator : « Cheptel : ventes, reformes, transferts, sorties
-- autorisees et autres mouvements prevus. » La policy ne le permettait
-- pas : le gestionnaire ne pouvait rien ecrire dans `livestock_events`.
-- L'ecart etait invisible a la lecture, puisque les deux moities vivent
-- dans deux fichiers qui ne se lisent pas ensemble.
--
-- LA MORTALITE RESTE A L'AGENT, SEUL. C'est lui qui compte les poules
-- mortes ; personne d'autre n'a ce droit, et c'est ce qui rend l'origine
-- d'une mortalite certaine. La regle « un geste appartient a un seul
-- role » tient donc toujours la ou elle compte.
--
-- L'ARRIVAGE EST PARTAGE, ET C'EST UN CHOIX. Le responsable garde la mise
-- en place ; le gestionnaire peut enregistrer un arrivage suivant, comme
-- il enregistre un achat d'aliment. Les deux gestes se ressemblent : une
-- entree en stock, une facture, une quantite.
-- =====================================================================

drop policy if exists livestock_events_insert on public.livestock_events;

create policy livestock_events_insert on public.livestock_events
  for insert to authenticated
  with check (
    app.has_farm_access(farm_id)
    and (
      (
        app.has_org_role(
          organization_id,
          array['farm_manager', 'farm_operator']::public.org_role[]
        )
        and event_type <> 'mortality'
      )
      or
      (
        app.has_org_role(
          organization_id,
          array['field_agent']::public.org_role[]
        )
        and event_type = 'mortality'
      )
    )
  );

comment on policy livestock_events_insert on public.livestock_events is
  'Responsable et gestionnaire enregistrent tout sauf la mortalite ; '
  'l''agent terrain enregistre la mortalite, et lui seul.';
