-- Customers couldn't pay for a swap: the "Review" step (bank_lookup) refused JEX's account at
-- the bank ("no open account with that number"), although bank_send accepts it since the swaps
-- migration. The lookup now accepts the same kinds as bank_send.
create or replace function public.bank_lookup(p_nation text, p_number text) returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare
  n public.nations := bank._nation(p_nation);
  c bank.customers := bank._my_customer(n.id);
  a bank.accounts;
begin
  if c.status is distinct from 'active' then raise exception 'only customers can look up accounts'; end if;
  select * into a from bank.accounts
   where number = upper(regexp_replace(p_number, '\s', '', 'g')) and nation_id = n.id
     and status = 'open' and kind in ('checking', 'savings', 'treasury', 'jex');
  if a.id is null then raise exception 'no open account with that number at this bank'; end if;
  return jsonb_build_object('number', a.number, 'name', bank._party_name(a.id));
end $$;
