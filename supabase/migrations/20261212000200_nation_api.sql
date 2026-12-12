-- The JEX API for connected members (v1): per-nation API keys, a nation profile, and
-- balance statements that check JEX's real account at the nation's central bank against
-- the ledger. Swaps and transfers come later (v2).
--
-- Keys look like jex_<64 hex>. Only a SHA-256 hash is stored; the key is shown once.
-- The website calls jex_api_* with the publishable key on the server; the API key is the
-- only thing that identifies the nation, so every function checks it first.

create table public.api_keys (
  id           uuid primary key default gen_random_uuid(),
  nation_id    uuid not null references public.nations(id),
  label        text not null check (char_length(label) between 2 and 80),
  prefix       text not null,
  key_hash     bytea not null unique,
  created_by   uuid references auth.users(id),
  created_at   timestamptz not null default now(),
  revoked_at   timestamptz,
  last_used_at timestamptz
);
alter table public.api_keys enable row level security;
create index api_keys_nation on public.api_keys (nation_id);

-- What a nation's central bank says JEX's account holds, next to what the ledger expects.
create table public.bank_statements (
  id             uuid primary key default gen_random_uuid(),
  nation_id      uuid not null references public.nations(id),
  currency_id    uuid not null references public.currencies(id),
  api_key_id     uuid references public.api_keys(id),
  reported_minor bigint not null,
  expected_minor bigint not null,
  as_of          timestamptz not null,
  note           text check (note is null or char_length(note) <= 500),
  received_at    timestamptz not null default now()
);
alter table public.bank_statements enable row level security;
create index bank_statements_nation on public.bank_statements (nation_id, received_at desc);
create trigger bank_statements_append_only before update or delete on public.bank_statements
  for each row execute function public._no_change();

-- ------------------------------------------------------------------ helpers

-- The nation behind an API key, or an error. Records when the key was last used.
create function public._jex_api_nation(p_key text) returns public.nations
language plpgsql security definer set search_path = '' as $$
declare
  k public.api_keys;
  n public.nations;
begin
  if p_key is null or p_key !~ '^jex_[0-9a-f]{64}$' then raise exception 'invalid API key'; end if;
  select * into k from public.api_keys
   where key_hash = extensions.digest(p_key, 'sha256') and revoked_at is null;
  if k.id is null then raise exception 'invalid API key'; end if;
  if k.last_used_at is null or k.last_used_at < now() - interval '1 minute' then
    update public.api_keys set last_used_at = now() where id = k.id;
  end if;
  select * into n from public.nations where id = k.nation_id;
  return n;
end $$;

-- What JEX's account at the nation's bank should hold, in the currency's minor units.
-- member_bank is a contra account: its balance is minus the money JEX has there.
create function public._jex_expected_bank_balance(p_currency uuid) returns bigint
language sql stable security definer set search_path = '' as $$
  select coalesce(-(select balance from public.accounts where currency_id = p_currency and kind = 'member_bank'), 0);
$$;

-- ------------------------------------------------------------------ API

create function public.jex_api_nation(p_key text) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  n public.nations := public._jex_api_nation(p_key);
  c public.currencies;
begin
  select * into c from public.currencies where nation_id = n.id;
  return jsonb_build_object(
    'code', n.code, 'name', n.name, 'membership', n.membership, 'tier', n.tier,
    'suspension_reason', n.suspension_reason, 'joined_at', n.joined_at,
    'currency', case when c.id is null then null else
      jsonb_build_object('code', c.code, 'name', c.name, 'symbol', c.symbol, 'decimals', c.decimals) end,
    'jar', (select jsonb_build_object(
              'status', p.status, 'paused_reason', p.paused_reason, 'fee_bps', p.fee_bps,
              'currency_reserve', ca.balance::text, 'cwu_reserve', wa.balance::text,
              'starting_cwu', p.starting_cwu::text,
              'paid_in_cwu', greatest(wa.balance - p.starting_cwu, 0)::text, 'opened_at', p.opened_at)
              from public.pools p
              join public.accounts ca on ca.id = p.currency_account_id
              join public.accounts wa on wa.id = p.cwu_account_id
             where p.currency_id = c.id),
    'jex_account', case when c.id is null then null else jsonb_build_object(
      'expected_balance', public._jex_expected_bank_balance(c.id)::text,
      'last_statement', (select jsonb_build_object(
                           'reported_balance', s.reported_minor::text, 'expected_balance', s.expected_minor::text,
                           'matches', s.reported_minor = s.expected_minor, 'as_of', s.as_of, 'received_at', s.received_at)
                           from public.bank_statements s where s.nation_id = n.id
                          order by s.received_at desc limit 1)) end
  );
end $$;

-- The central bank reports what JEX's account holds (in whole units, e.g. '1250.50').
create function public.jex_api_report_statement(p_key text, p_balance text, p_as_of timestamptz default null,
                                                p_note text default null) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  n public.nations := public._jex_api_nation(p_key);
  c public.currencies;
  v_num numeric;
  v_minor bigint;
  v_expected bigint;
  v_key uuid;
begin
  select * into c from public.currencies where nation_id = n.id;
  if c.id is null then raise exception 'your country has no currency on JEX yet'; end if;
  if p_balance is null or btrim(p_balance) !~ '^-?[0-9]{1,15}([.][0-9]{1,6})?$' then
    raise exception 'balance must be a number like 1250.50';
  end if;
  v_num := btrim(p_balance)::numeric;
  if v_num * power(10, c.decimals) <> trunc(v_num * power(10, c.decimals)) then
    raise exception '% has % decimal places', c.code, c.decimals;
  end if;
  if p_as_of is not null and (p_as_of > now() + interval '5 minutes' or p_as_of < now() - interval '30 days') then
    raise exception 'as_of must be within the last 30 days';
  end if;
  if (select count(*) from public.bank_statements where nation_id = n.id and received_at > now() - interval '1 hour') >= 60 then
    raise exception 'too many statements: at most 60 an hour';
  end if;
  v_minor := (v_num * power(10, c.decimals))::bigint;
  v_expected := public._jex_expected_bank_balance(c.id);
  select id into v_key from public.api_keys
   where key_hash = extensions.digest(p_key, 'sha256');
  insert into public.bank_statements (nation_id, currency_id, api_key_id, reported_minor, expected_minor, as_of, note)
  values (n.id, c.id, v_key, v_minor, v_expected, coalesce(p_as_of, now()), nullif(btrim(coalesce(p_note, '')), ''));
  return jsonb_build_object(
    'currency', c.code, 'decimals', c.decimals,
    'reported_balance', v_minor::text, 'expected_balance', v_expected::text,
    'difference', (v_minor - v_expected)::text, 'matches', v_minor = v_expected);
end $$;

-- ------------------------------------------------------------------ admin

create function public.jex_admin_issue_api_key(p_nation text, p_label text) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  n public.nations;
  v_key text := 'jex_' || encode(extensions.gen_random_bytes(32), 'hex');
  v_id uuid;
begin
  if not public._jex_is_admin() then raise exception 'JEX admins only'; end if;
  select * into n from public.nations where code = upper(btrim(p_nation));
  if n.id is null then raise exception 'unknown country'; end if;
  if (select count(*) from public.api_keys where nation_id = n.id and revoked_at is null) >= 5 then
    raise exception 'a country can have at most 5 active keys; revoke one first';
  end if;
  insert into public.api_keys (nation_id, label, prefix, key_hash, created_by)
  values (n.id, btrim(coalesce(p_label, '')), left(v_key, 12), extensions.digest(v_key, 'sha256'), auth.uid())
  returning id into v_id;
  return jsonb_build_object('id', v_id, 'key', v_key, 'prefix', left(v_key, 12));
exception when check_violation then
  raise exception 'give the key a name (2 to 80 characters)';
end $$;

create function public.jex_admin_revoke_api_key(p_id uuid) returns jsonb
language plpgsql security definer set search_path = '' as $$
begin
  if not public._jex_is_admin() then raise exception 'JEX admins only'; end if;
  update public.api_keys set revoked_at = now() where id = p_id and revoked_at is null;
  if not found then raise exception 'that key doesn''t exist or is already revoked'; end if;
  return jsonb_build_object('ok', true);
end $$;

create function public.jex_admin_api_keys() returns jsonb
language plpgsql stable security definer set search_path = '' as $$
begin
  if not public._jex_is_admin() then raise exception 'JEX admins only'; end if;
  return jsonb_build_object(
    'keys', coalesce((
      select jsonb_agg(jsonb_build_object(
               'id', k.id, 'nation_code', n.code, 'nation_name', n.name, 'label', k.label, 'prefix', k.prefix,
               'created_at', k.created_at, 'revoked_at', k.revoked_at, 'last_used_at', k.last_used_at)
             order by k.revoked_at nulls first, n.name, k.created_at desc)
        from public.api_keys k join public.nations n on n.id = k.nation_id), '[]'::jsonb),
    'statements', coalesce((
      select jsonb_agg(x order by x ->> 'nation_name')
        from (select distinct on (s.nation_id) jsonb_build_object(
                     'nation_code', n.code, 'nation_name', n.name, 'currency', c.code, 'decimals', c.decimals,
                     'reported_balance', s.reported_minor::text, 'expected_balance', s.expected_minor::text,
                     'matches', s.reported_minor = s.expected_minor, 'as_of', s.as_of, 'received_at', s.received_at) x
                from public.bank_statements s
                join public.nations n on n.id = s.nation_id
                join public.currencies c on c.id = s.currency_id
               order by s.nation_id, s.received_at desc) latest), '[]'::jsonb)
  );
end $$;

-- ------------------------------------------------------------------ grants

do $$
declare f text;
begin
  foreach f in array array['_jex_api_nation(text)', '_jex_expected_bank_balance(uuid)'] loop
    execute format('revoke all on function public.%s from public, anon, authenticated', f);
  end loop;
  foreach f in array array['jex_api_nation(text)', 'jex_api_report_statement(text,text,timestamptz,text)'] loop
    execute format('revoke all on function public.%s from public', f);
    execute format('grant execute on function public.%s to anon, authenticated', f);
  end loop;
  foreach f in array array['jex_admin_issue_api_key(text,text)', 'jex_admin_revoke_api_key(uuid)', 'jex_admin_api_keys()'] loop
    execute format('revoke all on function public.%s from public, anon', f);
    execute format('grant execute on function public.%s to authenticated', f);
  end loop;
end $$;
