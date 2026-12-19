-- 1. Connected banks can offer one-click swap payment: GET {bank}/info may include `pay_url`, a page
--    at the bank where the customer approves a payment to JEX. The connection test saves it, and the
--    swap page opens {pay_url}?to=<JEX account>&amount=<decimal>&reference=<JEX ref> in a new tab.
-- 2. The swap form checks the payout account while it's typed: jex_server_hosted_account answers
--    for hosted banks (connected banks are asked over the protocol, GET {bank}/accounts/{number}).

alter table public.bank_links add column if not exists pay_url text
  check (pay_url is null or (pay_url ~ '^https?://[^[:space:]"''<>]+$' and char_length(pay_url) <= 300));

create or replace function public.jex_link_record_check(p_secret text, p_code text, p_result jsonb) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  n public.nations := public._jex_nation_for(p_code);
  c public.currencies;
  v_ok boolean := coalesce((p_result ->> 'ok')::boolean, false);
  v_bal text := p_result ->> 'balance';
  v_pay text := p_result ->> 'pay_url';
  v_minor bigint;
begin
  if not public._jex_server_ok(p_secret) then raise exception 'not allowed'; end if;
  select * into c from public.currencies where nation_id = n.id;
  if v_bal is not null and v_bal ~ '^-?[0-9]{1,15}([.][0-9]{1,8})?$' then
    v_minor := trunc(v_bal::numeric * power(10, coalesce(c.decimals, 0)))::bigint;
  else
    v_ok := false;
  end if;
  if v_pay is not null and (v_pay !~ '^https?://[^[:space:]"''<>]+$' or char_length(v_pay) > 300) then v_pay := null; end if;
  update public.bank_links set
    status = case when v_ok then 'verified' else 'failed' end,
    bank_name = left(p_result ->> 'bank_name', 120), protocol = left(p_result ->> 'protocol', 40),
    jex_account_number = left(p_result ->> 'jex_account_number', 60),
    pay_url = v_pay,
    last_balance_minor = case when v_ok then v_minor else last_balance_minor end,
    last_check = p_result -> 'checks', last_check_at = now(),
    verified_at = case when v_ok then now() else verified_at end
   where nation_id = n.id;
  if not found then raise exception 'no bank link'; end if;
  if v_ok and c.id is not null then
    insert into public.bank_statements (nation_id, currency_id, reported_minor, expected_minor, as_of, source, note)
    values (n.id, c.id, v_minor, public._jex_expected_bank_balance(c.id), now(), 'link_check', 'Connection test');
    perform public._jex_balance_reported(c.id, v_minor);
  end if;
  return jsonb_build_object('ok', v_ok);
end $$;

-- Where to pay for a swap out of this currency: {bank_name, account_number, membership, bank_url?, pay_url?}.
create or replace function public._jex_deposit_account(p_currency uuid) returns jsonb
language sql stable security definer set search_path = '' as $$
  select case when n.membership = 'hosted' then
           jsonb_build_object('membership', 'hosted', 'bank_name', coalesce(b.theme ->> 'displayName', n.name || ' central bank'),
                              'account_number', (select number from bank.accounts where nation_id = n.id and kind = 'jex'),
                              'bank_url', '/bank/' || lower(n.code))
         else jsonb_build_object('membership', 'connected', 'bank_name', coalesce(l.bank_name, n.name || ' central bank'),
                                 'account_number', l.jex_account_number,
                                 'pay_url', case when l.status = 'verified' and l.protocol = 'jex-bank/2' then l.pay_url end) end
    from public.currencies c
    join public.nations n on n.id = c.nation_id
    left join public.bank_links l on l.nation_id = n.id
    left join public.nation_branding b on b.nation_id = n.id
   where c.id = p_currency
$$;

-- Server only: can this hosted-bank account take a payout in this currency? No names.
create or replace function public.jex_server_hosted_account(p_secret text, p_currency text, p_account text) returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare
  v_acct text := upper(regexp_replace(coalesce(p_account, ''), '\s', '', 'g'));
  n public.nations;
  a bank.accounts;
begin
  if not public._jex_server_ok(p_secret) then raise exception 'not allowed'; end if;
  select nn.* into n from public.currencies c join public.nations nn on nn.id = c.nation_id
   where c.code = upper(btrim(coalesce(p_currency, ''))) and not c.is_cwu;
  if n.id is null or n.membership <> 'hosted' then raise exception 'not a hosted currency'; end if;
  select * into a from bank.accounts where nation_id = n.id and number = v_acct;
  return jsonb_build_object(
    'exists', a.id is not null,
    'can_receive', a.id is not null and a.kind in ('checking', 'savings') and a.status = 'open',
    'kind', a.kind, 'status', a.status);
end $$;

revoke all on function public.jex_server_hosted_account(text, text, text) from public;
grant execute on function public.jex_server_hosted_account(text, text, text) to anon, authenticated;
