-- Admin → Countries → Edit: change a country's details after it was added.
-- Names and the symbol can always change. The currency code, decimal places and banking mode can
-- only change while no money has moved in that currency (no jar, ledger entries, swaps, deposits,
-- or hosted-bank payments), because every stored amount is in minor units of those decimals.
-- The country code never changes (it's in addresses, cookies and account numbers).

create or replace function public._jex_currency_in_use(p_currency uuid) returns text
language sql stable security definer set search_path = '' as $$
  select case
    when exists (select 1 from public.pools where currency_id = p_currency) then 'it has a jar'
    when exists (select 1 from public.postings po join public.accounts a on a.id = po.account_id
                  where a.currency_id = p_currency) then 'money has moved in it on JEX''s books'
    when exists (select 1 from public.swaps where from_currency = p_currency or to_currency = p_currency) then 'it has swaps'
    when exists (select 1 from public.deposits where currency_id = p_currency) then 'it has deposits'
    when exists (select 1 from bank.transfers t join public.currencies c on c.nation_id = t.nation_id
                  where c.id = p_currency) then 'its hosted bank has payments'
  end
$$;

create or replace function public.jex_admin_edit_nation(p_code text, p jsonb) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  n public.nations;
  c public.currencies;
  v_name text := btrim(coalesce(p ->> 'name', ''));
  v_cur text := upper(btrim(coalesce(p ->> 'currency_code', '')));
  v_cur_name text := btrim(coalesce(p ->> 'currency_name', ''));
  v_symbol text := btrim(coalesce(p ->> 'symbol', ''));
  v_membership text := coalesce(p ->> 'membership', '');
  v_dec int;
  v_busy text;
  v_changes jsonb := '{}';
begin
  if not public._jex_is_admin() then raise exception 'JEX admins only'; end if;
  select * into n from public.nations where code = upper(btrim(coalesce(p_code, ''))) for update;
  if n.id is null then raise exception 'unknown country'; end if;
  select * into c from public.currencies where nation_id = n.id for update;
  if char_length(v_name) not between 2 and 120 then raise exception 'the country name must be 2 to 120 characters'; end if;
  if v_membership not in ('hosted', 'connected') then raise exception 'choose hosted or connected'; end if;
  if c.id is not null then
    if v_cur !~ '^[A-Z]{3,4}$' then raise exception 'the currency code must be 3 or 4 letters'; end if;
    if v_cur = 'CWU' then raise exception 'CWU is reserved'; end if;
    if char_length(v_cur_name) not between 2 and 120 then raise exception 'the currency name must be 2 to 120 characters'; end if;
    if char_length(v_symbol) not between 1 and 4 then raise exception 'the symbol must be 1 to 4 characters'; end if;
    begin
      v_dec := (p ->> 'decimals')::int;
    exception when others then raise exception 'decimals must be a whole number from 0 to 6';
    end;
    if v_dec is null or v_dec not between 0 and 6 then raise exception 'decimals must be a whole number from 0 to 6'; end if;
    if exists (select 1 from public.currencies where code = v_cur and id <> c.id) then
      raise exception 'currency code % is already used', v_cur;
    end if;
  end if;

  -- Changes that are only safe before any money has moved.
  if c.id is not null and (v_cur <> c.code or v_dec <> c.decimals) or v_membership <> n.membership then
    v_busy := case when c.id is not null then public._jex_currency_in_use(c.id) end;
    if v_busy is not null then
      raise exception 'the currency code, decimal places and banking can''t change any more: %', v_busy;
    end if;
    if n.membership = 'hosted' and v_membership = 'connected'
       and exists (select 1 from bank.accounts where nation_id = n.id) then
      raise exception 'its hosted bank is already set up, so it can''t switch to connected';
    end if;
  end if;

  if v_name <> n.name then v_changes := v_changes || jsonb_build_object('name', jsonb_build_array(n.name, v_name)); end if;
  if v_membership <> n.membership then v_changes := v_changes || jsonb_build_object('membership', jsonb_build_array(n.membership, v_membership)); end if;
  update public.nations set name = v_name, membership = v_membership where id = n.id;

  if c.id is not null then
    if v_cur <> c.code then v_changes := v_changes || jsonb_build_object('currency_code', jsonb_build_array(c.code, v_cur)); end if;
    if v_cur_name <> c.name then v_changes := v_changes || jsonb_build_object('currency_name', jsonb_build_array(c.name, v_cur_name)); end if;
    if v_symbol <> c.symbol then v_changes := v_changes || jsonb_build_object('symbol', jsonb_build_array(c.symbol, v_symbol)); end if;
    if v_dec <> c.decimals then v_changes := v_changes || jsonb_build_object('decimals', jsonb_build_array(c.decimals, v_dec)); end if;
    update public.currencies set code = v_cur, name = v_cur_name, symbol = v_symbol, decimals = v_dec where id = c.id;
  end if;

  if v_changes <> '{}' then
    perform public._jex_log('country_edited', n.code, coalesce(v_cur, c.code), null, v_changes);
  end if;
  return jsonb_build_object('ok', true, 'changed', v_changes);
exception when check_violation then
  raise exception 'please check the names, symbol and decimal places';
end $$;

-- For the edit form: which fields are still free to change.
create or replace function public.jex_admin_nation_locks() returns jsonb
language plpgsql stable security definer set search_path = '' as $$
begin
  if not public._jex_is_admin() then raise exception 'JEX admins only'; end if;
  return coalesce((
    select jsonb_object_agg(n.code, jsonb_build_object(
             'currency_locked', case when c.id is not null then public._jex_currency_in_use(c.id) end,
             'bank_set_up', exists (select 1 from bank.accounts where nation_id = n.id)))
      from public.nations n left join public.currencies c on c.nation_id = n.id), '{}');
end $$;

revoke all on function public._jex_currency_in_use(uuid) from public, anon, authenticated;
revoke all on function public.jex_admin_edit_nation(text, jsonb) from public, anon;
revoke all on function public.jex_admin_nation_locks() from public, anon;
grant execute on function public.jex_admin_edit_nation(text, jsonb) to authenticated;
grant execute on function public.jex_admin_nation_locks() to authenticated;
