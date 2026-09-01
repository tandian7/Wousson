-- =====================================================================
-- Un paiement ne peut pas depasser la vente qu'il regle
--
-- CONSTAT D'AUDIT (M-2). Un paiement de 999 999 999 GNF a ete accepte sur
-- une vente de 3 840 000 : `sale_balances.outstanding_amount` est passe a
-- moins 998 159 999. Rien ne bornait le cumul.
--
-- CE QUE CELA CASSE. La creance de l'organisation devient fausse ; le
-- total des creances aussi, puisque la vue somme des soldes negatifs ; et
-- l'alerte « creance en retard » ne part jamais pour cette vente. Une
-- faute de frappe -- un zero de trop sur un clavier de telephone --
-- suffit. C'est l'integrite financiere, troisieme priorite de
-- `CLAUDE.md`.
--
-- LE MODELE D'ANNULATION, RELEVE ET NON SUPPOSE :
--
--   * `payments.amount` porte `check (amount > 0)`. Une annulation n'est
--     donc PAS un paiement negatif -- le schema l'interdit.
--   * `financial_status` vaut draft / confirmed / cancelled / reversed, et
--     l'en-tete de la migration finance dit : « une correction se fait par
--     contre-ecriture (`reversed`) ».
--   * `sale_balances` ne somme que les paiements `confirmed` d'une vente
--     `confirmed`.
--   * `payments.reverses_payment_id` et `sales.reverses_sale_id` existent
--     et ne sont appeles PAR AUCUN code aujourd'hui -- ni RPC, ni depot
--     Flutter, ni test. Ce sont des emplacements, pas un mecanisme en
--     service.
--
-- CONSEQUENCE POUR CETTE REGLE : elle ne compte que le `confirmed`. Un
-- paiement passe a `cancelled` ou `reversed` cesse de compter et libere
-- la place -- ce qu'une contre-ecriture doit precisement faire. Aucune
-- derogation n'est ecrite pour `reverses_sale_id` : une vente
-- d'annulation est une vente a part entiere, avec son propre
-- `total_amount`, et les paiements qui s'y rapportent sont bornes par ce
-- total-la. Une derogation generale y ouvrirait un trou sans raison, et
-- un test le demontre plutot que ce commentaire.
--
-- =====================================================================
-- LA CONCURRENCE EST LE POINT DELICAT
--
-- Deux paiements de 60 sur un solde de 100, lances en meme temps : sous
-- READ COMMITTED, chacun lit une somme qui ignore l'autre, et les deux
-- passent. Un `select sum(...)` suivi d'un `insert` ne protege rien.
--
-- LE VERROU D'ABORD, LA SOMME ENSUITE. L'ordre EST la propriete :
--
--   1. `select ... from sales where id = ... for no key update` prend le
--      verrou de la ligne de vente. La seconde transaction s'y arrete.
--   2. La premiere valide. Le verrou tombe.
--   3. La seconde repart. Sa requete de somme -- instruction SUIVANTE,
--      donc NOUVEL instantane sous READ COMMITTED -- voit le paiement que
--      la premiere vient de valider, et refuse.
--
-- Sommer avant de verrouiller laisserait les deux passer : la somme
-- daterait d'avant l'attente.
--
-- `for no key update` plutot que `for update` : il exclut mutuellement
-- deux paiements sur la meme vente, ce qu'on veut, sans bloquer les
-- verifications de cle etrangere qui prennent un `for key share`.
-- =====================================================================

create or replace function app.guard_payment_within_sale_total()
returns trigger
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_total numeric(16, 2);
  v_autres numeric(16, 2);
begin
  -- UN PAIEMENT QUI NE COMPTE PAS NE PEUT PAS DEPASSER. Brouillon,
  -- annule, contre-passe : `sale_balances` les ignore, cette regle aussi.
  -- Le passage de `draft` a `confirmed` repasse ici, et c'est la que le
  -- controle mord.
  if new.status <> 'confirmed' then
    return new;
  end if;

  select s.total_amount
    into v_total
  from public.sales s
  where s.id = new.sale_id
  for no key update;

  -- Vente absente : la cle etrangere `payments_sale_fkey` tranchera, et
  -- son message est plus clair que le notre.
  if v_total is null then
    return new;
  end if;

  -- `p.id <> new.id` : sur une modification, la ligne en cours de
  -- reecriture ne doit pas se compter deux fois. Sur une insertion, la
  -- ligne n'existe pas encore et l'exclusion ne retire rien.
  select coalesce(sum(p.amount), 0)
    into v_autres
  from public.payments p
  where p.sale_id = new.sale_id
    and p.status = 'confirmed'
    and p.id <> new.id;

  if v_autres + new.amount > v_total then
    raise exception
      'ce reglement porterait le total encaisse a % pour une vente de %',
      v_autres + new.amount, v_total
      using errcode = '23514',
            hint = 'saisir au plus le solde restant, ou contre-passer un '
                   'reglement precedent';
  end if;

  return new;
end;
$fn$;

comment on function app.guard_payment_within_sale_total() is
  'Interdit que le cumul des paiements confirmes d une vente depasse son total. Verrouille la ligne de vente avant de sommer, pour que deux paiements concurrents ne passent pas tous les deux.';


-- APRES `payments_subscription` dans l'ordre alphabetique, et c'est
-- voulu : une organisation dont l'abonnement est echu doit lire « saisie
-- suspendue », pas un detail de comptabilite.
create trigger payments_within_sale_total
  before insert or update on public.payments
  for each row execute function app.guard_payment_within_sale_total();
