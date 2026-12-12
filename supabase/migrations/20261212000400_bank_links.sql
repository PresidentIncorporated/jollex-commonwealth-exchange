-- Bank links: every member bank must speak the JEX Bank Protocol (jex-bank/1) before its
-- currency can be listed (its jar opened). Countries manage their own link and API keys
-- through their representatives; JEX's server runs the connection test and records it.
--
-- Listing rule (enforced in jex_admin_open_pool):
--   connected bank: link verified by a passing test in the last 24 hours, and JEX's account
--                   at the bank holds at least the money the jar will hold;
--   hosted bank:    the bank is set up on JEX and its JEX account holds that money.

-- ---------------------------------------------------------------- representatives

create table public.nation_reps (
  nation_id uuid not null references public.nations(id),
  user_id   uuid not null references auth.users(id) on delete cascade,
  added_by  uuid,
  added_at  timestamptz not null default now(),
  primary key (nation_id, user_id)
);
alter table public.nation_reps enable row level security;

-- Who may run a country's JEX settings: JEX admins, its representatives, and (hosted banks) its governors.
create function public._jex_can_manage_nation(p_nation uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select public._jex_is_admin()
      or exists (select 1 from public.nation_reps where nation_id = p_nation and user_id = auth.uid())
      or exists (select 1 from bank.staff where nation_id = p_nation and user_id = auth.uid() and role = 'governor');
$$;

create function public._jex_nation_for(p_code text) returns public.nations
language plpgsql stable security definer set search_path = '' as $$
declare n public.nations;
begin
  select * into n from public.nations where code = upper(btrim(coalesce(p_code, '')));
  if n.id is null or not public._jex_can_manage_nation(n.id) then raise exception 'you don''t manage that country'; end if;
  return n;
end $$;

-- ---------------------------------------------------------------- links and server keys

create table public.bank_links (
  nation_id          uuid primary key references public.nations(id),
  base_url           text not null check (base_url ~ '^https?://[^[:space:]]+$' and char_length(base_url) <= 300),
  access_key         text not null check (char_length(access_key) between 16 and 300),
  status             text not null default 'unverified' check (status in ('unverified', 'verified', 'failed')),
  bank_name          text,
  protocol           text,
  jex_account_number text,
  last_balance_minor bigint,
  last_check         jsonb,
  last_check_at      timestamptz,
  verified_at        timestamptz,
  updated_by         uuid,
  updated_at         timestamptz not null default now()
);
alter table public.bank_links enable row level security;

-- The JEX web server proves itself with a secret (env JEX_SERVER_SECRET); only its hash is here.
-- It lets the server read a bank's access key and record connection tests, so a person can't
-- record a fake "passed" result by calling the database directly.
create table public.jex_server_keys (
  key_hash   bytea primary key,
  label      text not null,
  created_at timestamptz not null default now()
);
alter table public.jex_server_keys enable row level security;

create function public._jex_server_ok(p_secret text) returns boolean
language sql stable security definer set search_path = '' as $$
  select p_secret is not null and char_length(p_secret) >= 32
     and exists (select 1 from public.jex_server_keys where key_hash = extensions.digest(p_secret, 'sha256'));
$$;

alter table public.bank_statements add column source text not null default 'api'
  check (source in ('api', 'link_check'));

-- What JEX's account at a bank must hold for the jar to open: a reason, or null when it may.
create function public._jex_listing_blocker(p_nation uuid, p_extra bigint) returns text
language plpgsql stable security definer set search_path = '' as $$
declare
  n public.nations;
  c public.currencies;
  l public.bank_links;
  v_expected bigint;
  v_have bigint;
begin
  select * into n from public.nations where id = p_nation;
  select * into c from public.currencies where nation_id = p_nation;
  if c.id is null then return 'the country has no currency yet'; end if;
  if n.tier = 'suspended' then return 'the country is suspended'; end if;
  v_expected := public._jex_expected_bank_balance(c.id) + coalesce(p_extra, 0);
  if n.membership = 'hosted' then
    if not exists (select 1 from bank.accounts where nation_id = n.id and kind = 'issuance') then
      return 'set up the hosted bank first';
    end if;
    select balance into v_have from bank.accounts where nation_id = n.id and kind = 'jex';
  else
    select * into l from public.bank_links where nation_id = n.id;
    if l.nation_id is null then return 'the country hasn''t connected its bank to JEX yet'; end if;
    if l.status <> 'verified' then return 'the bank''s connection test hasn''t passed yet'; end if;
    if l.last_check_at < now() - interval '24 hours' then return 'run the connection test again (the last pass is over 24 hours old)'; end if;
    v_have := l.last_balance_minor;
  end if;
  if coalesce(v_have, 0) < v_expected then
    return format('JEX''s account at the bank holds %s %s but needs at least %s',
                  rtrim(to_char(coalesce(v_have, 0)::numeric / power(10, c.decimals), 'FM999,999,999,999,990.999999'), '.'), c.code,
                  rtrim(to_char(v_expected::numeric / power(10, c.decimals), 'FM999,999,999,999,990.999999'), '.'));
  end if;
  return null;
end $$;

-- ---------------------------------------------------------------- country console

create function public._jex_issue_key(p_nation uuid, p_label text) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  v_key text := 'jex_' || encode(extensions.gen_random_bytes(32), 'hex');
  v_id uuid;
begin
  if (select count(*) from public.api_keys where nation_id = p_nation and revoked_at is null) >= 5 then
    raise exception 'a country can have at most 5 active keys; revoke one first';
  end if;
  insert into public.api_keys (nation_id, label, prefix, key_hash, created_by)
  values (p_nation, btrim(coalesce(p_label, '')), left(v_key, 12), extensions.digest(v_key, 'sha256'), auth.uid())
  returning id into v_id;
  return jsonb_build_object('id', v_id, 'key', v_key, 'prefix', left(v_key, 12));
exception when check_violation then
  raise exception 'give the key a name (2 to 80 characters)';
end $$;

create function public.jex_country(p_code text) returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare
  n public.nations := public._jex_nation_for(p_code);
  c public.currencies;
  l public.bank_links;
begin
  select * into c from public.currencies where nation_id = n.id;
  select * into l from public.bank_links where nation_id = n.id;
  return jsonb_build_object(
    'code', n.code, 'name', n.name, 'membership', n.membership, 'tier', n.tier, 'is_sandbox', n.is_sandbox,
    'suspension_reason', n.suspension_reason, 'joined_at', n.joined_at,
    'currency', case when c.id is null then null else
      jsonb_build_object('code', c.code, 'name', c.name, 'symbol', c.symbol, 'decimals', c.decimals) end,
    'jar', (select jsonb_build_object('status', p.status, 'paused_reason', p.paused_reason, 'fee_bps', p.fee_bps,
                                      'currency_reserve', ca.balance::text, 'cwu_reserve', wa.balance::text,
                                      'starting_cwu', p.starting_cwu::text, 'opened_at', p.opened_at)
              from public.pools p join public.accounts ca on ca.id = p.currency_account_id
              join public.accounts wa on wa.id = p.cwu_account_id where p.currency_id = c.id),
    'expected_balance', case when c.id is null then null else public._jex_expected_bank_balance(c.id)::text end,
    'link', case when l.nation_id is null then null else jsonb_build_object(
      'base_url', l.base_url, 'key_hint', '…' || right(l.access_key, 4), 'status', l.status,
      'bank_name', l.bank_name, 'protocol', l.protocol, 'jex_account_number', l.jex_account_number,
      'last_balance', l.last_balance_minor::text, 'last_check', l.last_check, 'last_check_at', l.last_check_at,
      'verified_at', l.verified_at, 'updated_at', l.updated_at) end,
    'hosted_bank', case when n.membership <> 'hosted' then null else jsonb_build_object(
      'set_up', exists (select 1 from bank.accounts where nation_id = n.id and kind = 'issuance'),
      'jex_account_number', (select number from bank.accounts where nation_id = n.id and kind = 'jex'),
      'jex_balance', (select balance::text from bank.accounts where nation_id = n.id and kind = 'jex')) end,
    'listing_blocker', case when c.id is null then 'the country has no currency yet'
                            when exists (select 1 from public.pools where currency_id = c.id) then null
                            else public._jex_listing_blocker(n.id, 0) end,
    'keys', coalesce((select jsonb_agg(jsonb_build_object('id', k.id, 'label', k.label, 'prefix', k.prefix,
                                'created_at', k.created_at, 'revoked_at', k.revoked_at, 'last_used_at', k.last_used_at)
                                order by k.revoked_at nulls first, k.created_at desc)
                       from public.api_keys k where k.nation_id = n.id), '[]'::jsonb),
    'statements', coalesce((select jsonb_agg(x order by x ->> 'received_at' desc) from (
        select jsonb_build_object('reported', s.reported_minor::text, 'expected', s.expected_minor::text,
                                  'matches', s.reported_minor = s.expected_minor, 'source', s.source,
                                  'as_of', s.as_of, 'received_at', s.received_at) x
          from public.bank_statements s where s.nation_id = n.id order by s.received_at desc limit 10) t), '[]'::jsonb),
    'reps', coalesce((select jsonb_agg(u.email order by u.email) from public.nation_reps r
                       join auth.users u on u.id = r.user_id where r.nation_id = n.id), '[]'::jsonb)
  );
end $$;

create function public.jex_country_set_link(p_code text, p_base_url text, p_access_key text) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  n public.nations := public._jex_nation_for(p_code);
  v_url text := rtrim(btrim(coalesce(p_base_url, '')), '/');
  v_key text := btrim(coalesce(p_access_key, ''));
begin
  if n.membership <> 'connected' then raise exception 'hosted banks are linked automatically'; end if;
  if v_url !~ '^https?://[^[:space:]/]+' or char_length(v_url) > 300 then raise exception 'enter the bank''s JEX address, like https://bank.example/jex/v1'; end if;
  if char_length(v_key) not between 16 and 300 then raise exception 'paste the access key the bank gave you'; end if;
  insert into public.bank_links (nation_id, base_url, access_key, status, updated_by)
  values (n.id, v_url, v_key, 'unverified', auth.uid())
  on conflict (nation_id) do update set base_url = excluded.base_url, access_key = excluded.access_key,
    status = 'unverified', bank_name = null, protocol = null, jex_account_number = null, last_balance_minor = null,
    last_check = null, last_check_at = null, verified_at = null, updated_by = auth.uid(), updated_at = now();
  return jsonb_build_object('ok', true);
end $$;

create function public.jex_country_issue_api_key(p_code text, p_label text) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare n public.nations := public._jex_nation_for(p_code);
begin
  return public._jex_issue_key(n.id, p_label);
end $$;

create function public.jex_country_revoke_api_key(p_code text, p_id uuid) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare n public.nations := public._jex_nation_for(p_code);
begin
  update public.api_keys set revoked_at = now() where id = p_id and nation_id = n.id and revoked_at is null;
  if not found then raise exception 'that key doesn''t exist or is already revoked'; end if;
  return jsonb_build_object('ok', true);
end $$;

-- Server only: the link details needed to call the bank.
create function public.jex_link_for_check(p_secret text, p_code text) returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare
  n public.nations := public._jex_nation_for(p_code);
  l public.bank_links;
  c public.currencies;
begin
  if not public._jex_server_ok(p_secret) then raise exception 'not allowed'; end if;
  select * into l from public.bank_links where nation_id = n.id;
  if l.nation_id is null then raise exception 'the country hasn''t entered its bank''s details yet'; end if;
  select * into c from public.currencies where nation_id = n.id;
  return jsonb_build_object('base_url', l.base_url, 'access_key', l.access_key,
                            'currency', c.code, 'decimals', c.decimals);
end $$;

-- Server only: store a connection test. p_result = {ok, checks:[{name,ok,detail}], bank_name, protocol,
-- jex_account_number, balance:"123.45"|null}
create function public.jex_link_record_check(p_secret text, p_code text, p_result jsonb) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  n public.nations := public._jex_nation_for(p_code);
  c public.currencies;
  v_ok boolean := coalesce((p_result ->> 'ok')::boolean, false);
  v_bal text := p_result ->> 'balance';
  v_minor bigint;
begin
  if not public._jex_server_ok(p_secret) then raise exception 'not allowed'; end if;
  select * into c from public.currencies where nation_id = n.id;
  if v_bal is not null and v_bal ~ '^-?[0-9]{1,15}([.][0-9]{1,8})?$' then
    v_minor := trunc(v_bal::numeric * power(10, coalesce(c.decimals, 0)))::bigint;
  else
    v_ok := false;
  end if;
  update public.bank_links set
    status = case when v_ok then 'verified' else 'failed' end,
    bank_name = left(p_result ->> 'bank_name', 120), protocol = left(p_result ->> 'protocol', 40),
    jex_account_number = left(p_result ->> 'jex_account_number', 60),
    last_balance_minor = case when v_ok then v_minor else last_balance_minor end,
    last_check = p_result -> 'checks', last_check_at = now(),
    verified_at = case when v_ok then now() else verified_at end
   where nation_id = n.id;
  if not found then raise exception 'no bank link'; end if;
  if v_ok and c.id is not null then
    insert into public.bank_statements (nation_id, currency_id, reported_minor, expected_minor, as_of, source, note)
    values (n.id, c.id, v_minor, public._jex_expected_bank_balance(c.id), now(), 'link_check', 'Connection test');
  end if;
  return jsonb_build_object('ok', v_ok);
end $$;

-- ---------------------------------------------------------------- admin

create function public.jex_admin_set_rep(p_code text, p_email text, p_on boolean) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  n public.nations;
  v_user uuid;
begin
  if not public._jex_is_admin() then raise exception 'JEX admins only'; end if;
  select * into n from public.nations where code = upper(btrim(coalesce(p_code, '')));
  if n.id is null then raise exception 'unknown country'; end if;
  select id into v_user from auth.users where lower(email) = lower(btrim(coalesce(p_email, '')));
  if v_user is null then raise exception 'no JEX login with that email; they need to sign up first'; end if;
  if p_on then
    insert into public.nation_reps (nation_id, user_id, added_by) values (n.id, v_user, auth.uid()) on conflict do nothing;
  else
    delete from public.nation_reps where nation_id = n.id and user_id = v_user;
  end if;
  return jsonb_build_object('ok', true);
end $$;

-- Adding a country can name its first representative ('rep_email').
create or replace function public.jex_admin_add_nation(p jsonb) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  v_nation uuid;
  v_code text := upper(btrim(coalesce(p ->> 'code', '')));
  v_cur text := upper(btrim(coalesce(p ->> 'currency_code', '')));
  v_dec int;
  v_rep text := nullif(btrim(coalesce(p ->> 'rep_email', '')), '');
  v_rep_id uuid;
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
  if v_rep is not null then
    select id into v_rep_id from auth.users where lower(email) = lower(v_rep);
    if v_rep_id is null then raise exception 'the representative needs a JEX login first'; end if;
  end if;
  insert into public.nations (code, name, membership, tier, is_sandbox)
  values (v_code, btrim(p ->> 'name'), p ->> 'membership', coalesce(p ->> 'tier', 'member'),
          coalesce((p ->> 'is_sandbox')::boolean, false))
  returning id into v_nation;
  insert into public.currencies (code, name, symbol, decimals, nation_id)
  values (v_cur, btrim(p ->> 'currency_name'), btrim(p ->> 'symbol'), v_dec, v_nation);
  if v_rep_id is not null then
    insert into public.nation_reps (nation_id, user_id, added_by) values (v_nation, v_rep_id, auth.uid());
  end if;
  return jsonb_build_object('ok', true, 'code', v_code);
exception when check_violation then
  raise exception 'please check the country and currency names (2 to 120 characters)';
end $$;

-- Opening a jar (listing a currency) now needs a working bank link and the money at the bank.
create or replace function public.jex_admin_open_pool(p_currency text, p_currency_amount numeric, p_starting_cwu numeric,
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
  v_block text;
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
  v_block := public._jex_listing_blocker(n.id, v_amt);
  if v_block is not null then raise exception 'can''t list % yet: %', c.code, v_block; end if;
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

-- Admin overview of every country's bank link, for the Countries and Connections pages.
create function public.jex_admin_links() returns jsonb
language plpgsql stable security definer set search_path = '' as $$
begin
  if not public._jex_is_admin() then raise exception 'JEX admins only'; end if;
  return coalesce((
    select jsonb_agg(jsonb_build_object(
             'code', n.code, 'name', n.name, 'membership', n.membership, 'is_sandbox', n.is_sandbox,
             'currency', c.code, 'decimals', c.decimals,
             'listed', exists (select 1 from public.pools p where p.currency_id = c.id),
             'link_status', case when n.membership = 'hosted' then
                                   case when exists (select 1 from bank.accounts b where b.nation_id = n.id and b.kind = 'issuance')
                                        then 'hosted' else 'not_set_up' end
                                 else coalesce(l.status, 'none') end,
             'base_url', l.base_url, 'bank_name', l.bank_name, 'jex_account_number', coalesce(l.jex_account_number,
                 (select b.number from bank.accounts b where b.nation_id = n.id and b.kind = 'jex')),
             'balance', coalesce(l.last_balance_minor, (select b.balance from bank.accounts b where b.nation_id = n.id and b.kind = 'jex'))::text,
             'last_check_at', l.last_check_at,
             'blocker', case when c.id is null then 'no currency yet'
                             when exists (select 1 from public.pools p where p.currency_id = c.id) then null
                             else public._jex_listing_blocker(n.id, 0) end,
             'reps', coalesce((select jsonb_agg(u.email order by u.email) from public.nation_reps r
                                join auth.users u on u.id = r.user_id where r.nation_id = n.id), '[]'::jsonb)
           ) order by n.name)
      from public.nations n
      left join public.currencies c on c.nation_id = n.id
      left join public.bank_links l on l.nation_id = n.id), '[]'::jsonb);
end $$;

-- ---------------------------------------------------------------- me + prices

create or replace function public.jex_me() returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare v_email text;
begin
  if auth.uid() is null then return null; end if;
  select email into v_email from auth.users where id = auth.uid();
  return jsonb_build_object(
    'email', v_email,
    'is_admin', public._jex_is_admin(),
    'is_maintainer', public._jex_is_maintainer(),
    'countries', coalesce((
      select jsonb_agg(jsonb_build_object('code', n.code, 'name', n.name) order by n.name)
        from public.nations n
       where exists (select 1 from public.nation_reps r where r.nation_id = n.id and r.user_id = auth.uid())
          or exists (select 1 from bank.staff s where s.nation_id = n.id and s.user_id = auth.uid() and s.role = 'governor')),
      '[]'::jsonb),
    'applications', coalesce((
      select jsonb_agg(public._jex_application_json(a) order by a.created_at desc)
      from public.membership_applications a where a.user_id = auth.uid()), '[]'::jsonb)
  );
end $$;

-- Price of one unit of a currency in CWU after every change to its jar, oldest first.
-- Public, like the markets; test (sandbox) currencies only for JEX admins.
create function public.exchange_price_history(p_code text) returns jsonb
language sql stable security definer set search_path = '' as $$
  with jar as (
    select p.currency_account_id ca, p.cwu_account_id wa, c.decimals
      from public.pools p
      join public.currencies c on c.id = p.currency_id
      join public.nations n on n.id = c.nation_id
     where c.code = upper(btrim(p_code)) and (not n.is_sandbox or public._jex_is_admin())
  ), moves as (
    select j.created_at t, j.kind,
           sum(case when po.account_id = jar.ca then po.amount else 0 end) dc,
           sum(case when po.account_id = jar.wa then po.amount else 0 end) dw
      from jar
      join public.postings po on po.account_id in (jar.ca, jar.wa)
      join public.journal_entries j on j.id = po.journal_id
     group by j.id, j.created_at, j.kind
  ), running as (
    select t, kind, dw, sum(dc) over w cur, sum(dw) over w cwu
      from moves window w as (order by t rows between unbounded preceding and current row)
  )
  select jsonb_build_object(
    'points', coalesce((select jsonb_agg(jsonb_build_array(
                 (extract(epoch from r.t) * 1000)::bigint,
                 round((r.cwu::numeric / 1000000) / nullif(r.cur::numeric / power(10::numeric, (select decimals from jar)), 0), 10))
               order by r.t) from running r), '[]'::jsonb),
    'volume_24h_cwu', (select coalesce(sum(abs(dw)), 0)::text from running where kind = 'swap' and t > now() - interval '24 hours'),
    'trades_24h', (select count(*) from running where kind = 'swap' and t > now() - interval '24 hours'));
$$;


-- One row per jar for the markets screen and the ticker: price now, price 24 hours ago (or at
-- opening), 24h volume and the last 30 price points for a sparkline. Same visibility as above.
create function public.exchange_tickers() returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare
  r record;
  h jsonb;
  pts jsonb;
  v_now numeric;
  v_then numeric;
  out jsonb := '[]'::jsonb;
  v_cut bigint := (extract(epoch from now() - interval '24 hours') * 1000)::bigint;
begin
  for r in select c.code from public.pools p join public.currencies c on c.id = p.currency_id
             join public.nations n on n.id = c.nation_id
            where not n.is_sandbox or public._jex_is_admin() order by c.code loop
    h := public.exchange_price_history(r.code);
    pts := coalesce(h -> 'points', '[]'::jsonb);
    if jsonb_array_length(pts) = 0 then continue; end if;
    v_now := (pts -> -1 ->> 1)::numeric;
    select (e ->> 1)::numeric into v_then from jsonb_array_elements(pts) e
     where (e ->> 0)::bigint <= v_cut order by (e ->> 0)::bigint desc limit 1;
    v_then := coalesce(v_then, (pts -> 0 ->> 1)::numeric);
    out := out || jsonb_build_object(
      'code', r.code, 'price', v_now, 'price_24h_ago', v_then,
      'change_24h', case when v_then > 0 then round((v_now - v_then) / v_then * 100, 4) else 0 end,
      'volume_24h_cwu', h ->> 'volume_24h_cwu', 'trades_24h', h -> 'trades_24h',
      'spark', (select coalesce(jsonb_agg(e -> 1 order by i), '[]'::jsonb) from jsonb_array_elements(pts) with ordinality t(e, i)
                 where i > jsonb_array_length(pts) - 30));
  end loop;
  return out;
end $$;

-- ---------------------------------------------------------------- grants

do $$
declare f text;
begin
  foreach f in array array['_jex_can_manage_nation(uuid)', '_jex_nation_for(text)', '_jex_server_ok(text)',
                           '_jex_listing_blocker(uuid,bigint)', '_jex_issue_key(uuid,text)'] loop
    execute format('revoke all on function public.%s from public, anon, authenticated', f);
  end loop;
  foreach f in array array['jex_country(text)', 'jex_country_set_link(text,text,text)',
                           'jex_country_issue_api_key(text,text)', 'jex_country_revoke_api_key(text,uuid)',
                           'jex_link_for_check(text,text)', 'jex_link_record_check(text,text,jsonb)',
                           'jex_admin_set_rep(text,text,boolean)', 'jex_admin_links()'] loop
    execute format('revoke all on function public.%s from public, anon', f);
    execute format('grant execute on function public.%s to authenticated', f);
  end loop;
  revoke all on function public.exchange_price_history(text) from public;
  grant execute on function public.exchange_price_history(text) to anon, authenticated;
  revoke all on function public.exchange_tickers() from public;
  grant execute on function public.exchange_tickers() to anon, authenticated;
end $$;
