-- JEX admin tools for the exchange: see every jar and rate, add member countries with
-- their currency, open a country's jar, pause/resume it, and change a country's level.
-- All money moves are double-entry journals (kind 'pool_open'), like everything else.

-- Everything the admin exchange page shows, including sandbox nations.
create function public.jex_admin_exchange() returns jsonb
language plpgsql stable security definer set search_path = '' as $$
begin
  if not public._jex_is_admin() then raise exception 'JEX admins only'; end if;
  return jsonb_build_object(
    'reserve_micro', (select a.balance::text from public.accounts a join public.currencies c on c.id = a.currency_id
                       where c.is_cwu and a.kind = 'cwu_reserve'),
    'nations', coalesce((
      select jsonb_agg(jsonb_build_object(
               'code', n.code, 'name', n.name, 'membership', n.membership, 'tier', n.tier,
               'is_sandbox', n.is_sandbox, 'suspension_reason', n.suspension_reason, 'joined_at', n.joined_at,
               'currency', case when c.id is null then null else jsonb_build_object(
                 'code', c.code, 'name', c.name, 'symbol', c.symbol, 'decimals', c.decimals) end,
               'has_pool', exists (select 1 from public.pools p where p.currency_id = c.id),
               'has_bank', exists (select 1 from bank.accounts b where b.nation_id = n.id and b.kind = 'issuance'),
               'governors', coalesce((select jsonb_agg(u.email order by u.email) from bank.staff s
                                        join auth.users u on u.id = s.user_id
                                       where s.nation_id = n.id and s.role = 'governor'), '[]'::jsonb)
             ) order by n.name)
        from public.nations n left join public.currencies c on c.nation_id = n.id), '[]'::jsonb),
    'markets', coalesce((
      select jsonb_agg(jsonb_build_object(
               'code', c.code, 'name', c.name, 'symbol', c.symbol, 'decimals', c.decimals,
               'nation_code', n.code, 'nation_name', n.name, 'tier', n.tier, 'is_sandbox', n.is_sandbox,
               'status', p.status, 'paused_reason', p.paused_reason, 'fee_bps', p.fee_bps,
               'currency_reserve', ca.balance::text, 'cwu_reserve', wa.balance::text,
               'starting_cwu', p.starting_cwu::text,
               'paid_in_cwu', greatest(wa.balance - p.starting_cwu, 0)::text, 'opened_at', p.opened_at
             ) order by c.code)
        from public.pools p
        join public.currencies c on c.id = p.currency_id
        join public.nations n on n.id = c.nation_id
        join public.accounts ca on ca.id = p.currency_account_id
        join public.accounts wa on wa.id = p.cwu_account_id), '[]'::jsonb),
    'approved_applications', coalesce((
      select jsonb_agg(jsonb_build_object(
               'id', a.id, 'country_name', a.country_name, 'currency_name', a.currency_name,
               'currency_code', a.currency_code, 'bank_mode', a.bank_mode, 'contact_email', a.contact_email)
             order by a.reviewed_at desc)
        from public.membership_applications a
       where a.status = 'approved'
         and not exists (select 1 from public.currencies c where c.code = a.currency_code)), '[]'::jsonb)
  );
end $$;

-- Add a member country and its currency.
create function public.jex_admin_add_nation(p jsonb) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  v_nation uuid;
  v_code text := upper(btrim(coalesce(p ->> 'code', '')));
  v_cur text := upper(btrim(coalesce(p ->> 'currency_code', '')));
  v_dec int;
begin
  if not public._jex_is_admin() then raise exception 'JEX admins only'; end if;
  if v_code !~ '^[A-Z]{2}$' then raise exception 'the country code must be 2 letters'; end if;
  if v_cur !~ '^[A-Z]{3,4}$' then raise exception 'the currency code must be 3 or 4 letters'; end if;
  if v_cur = 'CWU' then raise exception 'CWU is reserved'; end if;
  if coalesce(p ->> 'membership', '') not in ('hosted', 'connected') then raise exception 'choose hosted or connected'; end if;
  if coalesce(p ->> 'tier', 'member') not in ('probation', 'member', 'trusted') then raise exception 'unknown level'; end if;
  begin
    v_dec := (p ->> 'decimals')::int;
  exception when others then raise exception 'decimals must be a whole number from 0 to 6';
  end;
  if v_dec is null or v_dec not between 0 and 6 then raise exception 'decimals must be a whole number from 0 to 6'; end if;
  if char_length(btrim(coalesce(p ->> 'symbol', ''))) not between 1 and 4 then raise exception 'the symbol must be 1 to 4 characters'; end if;
  if exists (select 1 from public.nations where code = v_code) then raise exception 'country code % is already used', v_code; end if;
  if exists (select 1 from public.currencies where code = v_cur) then raise exception 'currency code % is already used', v_cur; end if;
  insert into public.nations (code, name, membership, tier, is_sandbox)
  values (v_code, btrim(p ->> 'name'), p ->> 'membership', coalesce(p ->> 'tier', 'member'),
          coalesce((p ->> 'is_sandbox')::boolean, false))
  returning id into v_nation;
  insert into public.currencies (code, name, symbol, decimals, nation_id)
  values (v_cur, btrim(p ->> 'currency_name'), btrim(p ->> 'symbol'), v_dec, v_nation);
  return jsonb_build_object('ok', true, 'code', v_code);
exception when check_violation then
  raise exception 'please check the country and currency names (2 to 120 characters)';
end $$;

-- Open a country's jar: the country's money comes from JEX's account at its central bank
-- (the member_bank contra account), the starting CWU comes from the Commonwealth Reserve.
create function public.jex_admin_open_pool(p_currency text, p_currency_amount numeric, p_starting_cwu numeric,
                                           p_fee_bps int default 30) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  c public.currencies;
  n public.nations;
  v_cwu public.currencies;
  v_amt bigint;
  v_start bigint;
  v_bank uuid;
  v_reserve public.accounts;
  v_pool_cur uuid;
  v_pool_cwu uuid;
  v_journal uuid;
begin
  if not public._jex_is_admin() then raise exception 'JEX admins only'; end if;
  select * into c from public.currencies where code = upper(btrim(p_currency)) and not is_cwu;
  if c.id is null then raise exception 'unknown currency'; end if;
  select * into n from public.nations where id = c.nation_id;
  if n.tier = 'suspended' then raise exception 'this country is suspended'; end if;
  if exists (select 1 from public.pools where currency_id = c.id) then raise exception 'this currency already has a jar'; end if;
  select * into v_cwu from public.currencies where is_cwu;
  if p_currency_amount is null or p_currency_amount <= 0 or p_starting_cwu is null or p_starting_cwu <= 0 then
    raise exception 'both amounts must be more than 0';
  end if;
  if p_currency_amount * power(10, c.decimals) <> trunc(p_currency_amount * power(10, c.decimals)) then
    raise exception '% has % decimal places', c.code, c.decimals;
  end if;
  if p_starting_cwu * 1000000 <> trunc(p_starting_cwu * 1000000) then raise exception 'CWU has 6 decimal places'; end if;
  v_amt := (p_currency_amount * power(10, c.decimals))::bigint;
  v_start := (p_starting_cwu * 1000000)::bigint;
  if v_start > 1000000::bigint * 1000000 then raise exception 'a jar can start with at most 1,000,000 CWU'; end if;
  if p_fee_bps is null or p_fee_bps not between 0 and 1000 then raise exception 'the fee must be 0 to 1000 basis points'; end if;
  select * into v_reserve from public.accounts where currency_id = v_cwu.id and kind = 'cwu_reserve' for update;
  if v_reserve.balance < v_start then raise exception 'the Reserve doesn''t have that much CWU left'; end if;

  select id into v_bank from public.accounts where currency_id = c.id and kind = 'member_bank';
  if v_bank is null then
    insert into public.accounts (currency_id, kind, label, allow_negative)
    values (c.id, 'member_bank', 'JEX''s account at ' || n.name || '''s central bank', true)
    returning id into v_bank;
  end if;
  insert into public.accounts (currency_id, kind, label) values (c.id, 'pool', c.code || ' jar: ' || c.code)
  returning id into v_pool_cur;
  insert into public.accounts (currency_id, kind, label) values (v_cwu.id, 'pool', c.code || ' jar: CWU')
  returning id into v_pool_cwu;

  insert into public.journal_entries (kind, memo, idempotency_key)
  values ('pool_open', 'Open the ' || c.code || ' jar', 'pool_open:' || c.code)
  returning id into v_journal;
  insert into public.postings (journal_id, account_id, amount) values
    (v_journal, v_bank, -v_amt),
    (v_journal, v_pool_cur, v_amt),
    (v_journal, v_reserve.id, -v_start),
    (v_journal, v_pool_cwu, v_start);
  insert into public.pools (currency_id, currency_account_id, cwu_account_id, starting_cwu, fee_bps)
  values (c.id, v_pool_cur, v_pool_cwu, v_start, p_fee_bps);
  return jsonb_build_object('ok', true);
end $$;

create function public.jex_admin_set_pool_status(p_currency text, p_status text, p_reason text default null) returns jsonb
language plpgsql security definer set search_path = '' as $$
begin
  if not public._jex_is_admin() then raise exception 'JEX admins only'; end if;
  if p_status not in ('active', 'paused') then raise exception 'unknown status'; end if;
  if p_status = 'paused' and char_length(btrim(coalesce(p_reason, ''))) < 5 then
    raise exception 'write a short reason for pausing';
  end if;
  update public.pools p set status = p_status,
         paused_reason = case when p_status = 'paused' then btrim(p_reason) end
    from public.currencies c
   where c.id = p.currency_id and c.code = upper(btrim(p_currency));
  if not found then raise exception 'that jar doesn''t exist'; end if;
  return jsonb_build_object('ok', true);
end $$;

create function public.jex_admin_set_tier(p_nation text, p_tier text, p_reason text default null) returns jsonb
language plpgsql security definer set search_path = '' as $$
begin
  if not public._jex_is_admin() then raise exception 'JEX admins only'; end if;
  if p_tier not in ('probation', 'member', 'trusted', 'suspended') then raise exception 'unknown level'; end if;
  if p_tier = 'suspended' and char_length(btrim(coalesce(p_reason, ''))) < 5 then
    raise exception 'write a short reason for suspending';
  end if;
  update public.nations set tier = p_tier,
         suspended_at = case when p_tier = 'suspended' then now() end,
         suspension_reason = case when p_tier = 'suspended' then btrim(p_reason) end
   where code = upper(btrim(p_nation));
  if not found then raise exception 'unknown country'; end if;
  return jsonb_build_object('ok', true);
end $$;

do $$
declare f text;
begin
  foreach f in array array['jex_admin_exchange()', 'jex_admin_add_nation(jsonb)',
                           'jex_admin_open_pool(text,numeric,numeric,integer)',
                           'jex_admin_set_pool_status(text,text,text)', 'jex_admin_set_tier(text,text,text)'] loop
    execute format('revoke all on function public.%s from public, anon', f);
    execute format('grant execute on function public.%s to authenticated', f);
  end loop;
end $$;
