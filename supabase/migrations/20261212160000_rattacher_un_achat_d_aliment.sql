-- Un achat d'aliment se rattache à la fiche de son fournisseur (ADR-049).
--
-- La feuille Dépense enregistre l'achat par `record_feed_purchase`, puis
-- écrit `contact_id`. La garde de l'ADR-036 refusait toute modification
-- d'une dépense liée à un mouvement : l'achat était enregistré, et l'écran
-- affichait pourtant une erreur. Rattacher ne change ni montant ni
-- quantité ; seule cette colonne, et celles de suivi, passent.

create or replace function app.guard_feed_purchase_columns()
returns trigger
language plpgsql
set search_path = ''
as $fn$
declare
  v_suivi text[] := array['contact_id', 'updated_at', 'updated_by', 'version'];
begin
  if current_user not in ('authenticated', 'anon') then
    return new;
  end if;

  if tg_op = 'INSERT' then
    if new.purchase_item_id is not null or new.inventory_movement_id is not null then
      raise exception 'un achat d’aliment s’enregistre par la feuille Dépense'
        using errcode = '42501';
    end if;
    return new;
  end if;

  if old.inventory_movement_id is not null then
    if (to_jsonb(new) - v_suivi) = (to_jsonb(old) - v_suivi) then
      return new;
    end if;
    raise exception 'cette dépense a fait entrer de l’aliment en stock : la corriger ou l’annuler depuis sa feuille'
      using errcode = '42501';
  end if;

  -- Une ancienne depense ne devient pas un achat parce qu'on la reprend.
  if new.purchase_item_id is not null or new.inventory_movement_id is not null then
    raise exception 'une dépense existante ne devient pas un achat d’aliment'
      using errcode = '42501';
  end if;

  return new;
end;
$fn$;

revoke all on function app.guard_feed_purchase_columns() from public, anon, authenticated;
