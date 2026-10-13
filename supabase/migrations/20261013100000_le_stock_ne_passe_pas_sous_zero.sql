-- =====================================================================
-- Le stock ne passe jamais sous zero (ADR-034)
--
-- Rien ne l'empechait. Seul le compteur de la feuille Aliment plafonnait
-- la quantite, en silence ; une perte saisie depuis Stocks, ou deux
-- appareils sortant le meme sac, passaient, et `inventory_levels`
-- affichait un niveau negatif.
--
-- LE VERROU D'ABORD, LA SOMME ENSUITE, comme pour les reglements
-- (`guard_payment_within_sale_total`). Deux sorties concurrentes sur le
-- meme article s'arretent sur la ligne de l'article ; la seconde, quand
-- elle repart, somme dans un nouvel instantane et voit la premiere.
--
-- Seule l'insertion est gardee : `inventory_movements` n'a aucune policy
-- de mise a jour, un mouvement ne se modifie pas.
-- =====================================================================

create or replace function app.guard_stock_not_negative()
returns trigger
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_disponible numeric;
begin
  -- Une entree ne peut pas vider un stock.
  if new.movement_type in ('purchase', 'adjustment_in', 'transfer_in') then
    return new;
  end if;

  perform 1
  from public.inventory_items i
  where i.id = new.item_id
  for no key update;

  -- Meme regle de signe que la vue `inventory_levels`.
  select coalesce(sum(
           case
             when m.movement_type in ('purchase', 'adjustment_in', 'transfer_in')
               then m.quantity
             else -m.quantity
           end
         ), 0)
    into v_disponible
  from public.inventory_movements m
  where m.item_id = new.item_id;

  if new.quantity > v_disponible then
    raise exception
      'stock insuffisant : % disponible, % demandé',
      trim_scale(greatest(v_disponible, 0)), trim_scale(new.quantity)
      using errcode = '23514',
            hint = 'enregistrer d’abord une entrée, ou sortir au plus le stock disponible';
  end if;

  return new;
end;
$fn$;

comment on function app.guard_stock_not_negative() is
  'Refuse une sortie de stock qui rendrait le niveau de l article negatif. Verrouille l article avant de sommer, pour que deux sorties concurrentes ne passent pas toutes les deux.';

-- Une fonction de declencheur ne s'appelle pas : aucun role ne l'execute
-- directement (ATK-2, `hardening.test.mjs`).
revoke all on function app.guard_stock_not_negative()
  from public, anon, authenticated;

-- APRES `inventory_movements_subscription` dans l'ordre alphabetique : une
-- organisation dont l'abonnement est echu doit lire « saisie suspendue »,
-- pas un detail de stock.
create trigger inventory_movements_within_stock
  before insert on public.inventory_movements
  for each row execute function app.guard_stock_not_negative();
