-- One-click swap payment at hosted banks.
-- The swap page links to /bank/<code>/pay/<JEX reference>. The bank shows the payment
-- (JEX's account, the exact amount, the reference as the note) on its locked safety screen;
-- the customer picks an account and clicks Authorize. Only the person who started the swap
-- can pay it this way, and only while it is waiting for payment.

-- What the bank shows before the customer authorizes.
create or replace function public.bank_swap_bill(p_nation text, p_ref text) returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare
  n public.nations := bank._nation(p_nation);
  c bank.customers := bank._my_customer(n.id);
  s public.swaps;
  cf public.currencies;
  ct public.currencies;
  j bank.accounts;
begin
  if auth.uid() is null then raise exception 'sign in first'; end if;
  select * into s from public.swaps where reference = upper(btrim(coalesce(p_ref, '')));
  if s.id is null or s.user_id <> auth.uid() then
    raise exception 'no swap with that reference for this login';
  end if;
  select * into cf from public.currencies where id = s.from_currency;
  select * into ct from public.currencies where id = s.to_currency;
  if cf.nation_id <> n.id then raise exception 'this swap is paid at another bank'; end if;
  select * into j from bank.accounts where nation_id = n.id and kind = 'jex';
  return jsonb_build_object(
    'reference', s.reference,
    'status', s.status,
    'payable', s.status = 'awaiting_deposit' and s.expires_at > now() and j.id is not null,
    'expires_at', s.expires_at,
    'amount', s.amount_in::text,
    'to_code', ct.code,
    'to_decimals', ct.decimals,
    'quoted_out', s.quoted_out::text,
    'jex_number', j.number,
    'customer', c.status);
end $$;

-- Pays the swap: exactly its amount, to JEX's account, with the reference as the note.
-- The hosted-deposit trigger then runs the swap in the same transaction.
create or replace function public.bank_pay_swap(p_nation text, p_from uuid, p_ref text) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  n public.nations := bank._nation(p_nation);
  c bank.customers := bank._my_customer(n.id);
  s public.swaps;
  cf public.currencies;
  f bank.accounts;
  j bank.accounts;
  tr bank.transfers;
begin
  if c.status is distinct from 'active' then raise exception 'your customer record isn''t active'; end if;
  if n.tier = 'suspended' then raise exception 'this bank is suspended'; end if;
  select * into s from public.swaps where reference = upper(btrim(coalesce(p_ref, ''))) for update;
  if s.id is null or s.user_id <> auth.uid() then
    raise exception 'no swap with that reference for this login';
  end if;
  select * into cf from public.currencies where id = s.from_currency;
  if cf.nation_id <> n.id then raise exception 'this swap is paid at another bank'; end if;
  if s.status <> 'awaiting_deposit' then raise exception 'this swap isn''t waiting for payment any more'; end if;
  if s.expires_at <= now() then raise exception 'this quote has run out: start a new swap'; end if;
  select * into f from bank.accounts where id = p_from and customer_id = c.id and status = 'open';
  if f.id is null then raise exception 'choose one of your open accounts'; end if;
  select * into j from bank.accounts where nation_id = n.id and kind = 'jex' and status = 'open';
  if j.id is null then raise exception 'JEX has no open account at this bank'; end if;
  insert into bank.transfers (nation_id, from_account, to_account, amount, kind, note, created_by)
  values (n.id, f.id, j.id, s.amount_in, 'payment', s.reference, auth.uid())
  returning * into tr;
  select * into s from public.swaps where id = s.id;
  return jsonb_build_object('ref', tr.ref, 'amount', tr.amount::text, 'swap_status', s.status, 'reference', s.reference);
end $$;

revoke all on function public.bank_swap_bill(text, text) from public, anon;
revoke all on function public.bank_pay_swap(text, uuid, text) from public, anon;
grant execute on function public.bank_swap_bill(text, text) to authenticated;
grant execute on function public.bank_pay_swap(text, uuid, text) to authenticated;
