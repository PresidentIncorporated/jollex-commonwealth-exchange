-- Jar administration, the admin ledger and activity log, removing test countries,
-- currency pictures, and masked representative emails.
--
-- * Every jar has a set size: the currency amount (`pools.set_currency`) and CWU amount
--   (`pools.starting_cwu`) an admin put in. Trades move the jar away from it.
-- * A jar's size can only change while it is at its set size (no trade outstanding).
--   An admin can restore a traded jar to its set size; that posts an adjustment entry.
-- * A live country can't go back to test while its jar is away from its set size.
-- * Admin changes are written to `jex_admin_actions` (append-only).
-- * Removing a test country (and a currency picture) is in 20261214000100_remove_country.sql.

-- ---------------------------------------------------------------- purge switch
-- Removing a test country has to delete rows the append-only guards protect. Only code
-- running as the table owner (postgres, i.e. inside SECURITY DEFINER functions) with the
-- transaction-local flag jex.purge = 'on' gets past them.

create or replace function public._no_change() returns trigger
language plpgsql as $$
begin
  if current_setting('jex.purge', true) = 'on' and current_user = 'postgres' then
    return case when tg_op = 'DELETE' then old else new end;
  end if;
  raise exception '% is append-only', tg_table_name;
end $$;

create or replace function public._guard_account_update() returns trigger
language plpgsql as $$
begin
  if new.currency_id <> old.currency_id or new.kind <> old.kind
     or new.for_nation_id is distinct from old.for_nation_id
     or new.allow_negative <> old.allow_negative then
    raise exception 'account identity can''t change';
  end if;
  if old.locked and not new.locked then
    raise exception 'a locked account can''t be unlocked';
  end if;
  if new.balance <> old.balance and pg_trigger_depth() < 2
     and not (current_setting('jex.purge', true) = 'on' and current_user = 'postgres') then
    raise exception 'balances only change through postings';
  end if;
  return new;
end $$;

-- ---------------------------------------------------------------- jar set size

alter table public.pools add column set_currency bigint;
-- No swaps exist yet, so each jar's currency side is still what was put in.
update public.pools p set set_currency = a.balance from public.accounts a where a.id = p.currency_account_id;
alter table public.pools alter column set_currency set not null;
alter table public.pools add constraint pools_set_currency_positive check (set_currency > 0);

-- jex_admin_open_pool posts the opening entry before it inserts the jar, so the set size
-- is whatever the currency side holds at that moment.
create function public._pool_set_size() returns trigger
language plpgsql set search_path = '' as $$
begin
  if new.set_currency is null then
    select balance into new.set_currency from public.accounts where id = new.currency_account_id;
  end if;
  return new;
end $$;
create trigger pools_set_size before insert on public.pools
  for each row execute function public._pool_set_size();

create function public._jex_jar_at_set_size(p_pool uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select ca.balance = p.set_currency and wa.balance = p.starting_cwu
    from public.pools p
    join public.accounts ca on ca.id = p.currency_account_id
    join public.accounts wa on wa.id = p.cwu_account_id
   where p.id = p_pool
$$;

-- ---------------------------------------------------------------- activity log

create table public.jex_admin_actions (
  id            bigint generated always as identity primary key,
  at            timestamptz not null default now(),
  actor         uuid,
  actor_email   text,
  action        text not null,
  nation_code   text,
  currency_code text,
  reason        text,
  details       jsonb,
  journal_id    uuid
);
alter table public.jex_admin_actions enable row level security;
create index jex_admin_actions_at on public.jex_admin_actions (id desc);
create trigger jex_admin_actions_append_only before update or delete on public.jex_admin_actions
  for each row execute function public._no_change();

create function public._jex_log(p_action text, p_nation text, p_currency text, p_reason text,
                                p_details jsonb default null, p_journal uuid default null) returns void
language sql security definer set search_path = '' as $$
  insert into public.jex_admin_actions (actor, actor_email, action, nation_code, currency_code, reason, details, journal_id)
  values (auth.uid(), (select email from auth.users where id = auth.uid()), p_action, p_nation, p_currency,
          nullif(btrim(coalesce(p_reason, '')), ''), p_details, p_journal);
$$;

-- "500,000 AUR / 50,000 CWU" for the activity log.
create function public._jex_jar_size_text(p_currency bigint, p_cwu bigint, p_code text, p_decimals int) returns text
language sql immutable set search_path = '' as $$
  select rtrim(rtrim(to_char(p_currency::numeric / power(10, p_decimals), 'FM999,999,999,999,990.999999'), '0'), '.') || ' ' || p_code
         || ' / ' || rtrim(rtrim(to_char(p_cwu::numeric / 1000000, 'FM999,999,999,999,990.999999'), '0'), '.') || ' CWU';
$$;

-- Changes made by the older admin functions are logged by triggers.
create function public._jex_log_nation() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  if current_setting('jex.purge', true) = 'on' then return null; end if;
  if tg_op = 'INSERT' then
    perform public._jex_log('country_added', new.code, null, null,
      jsonb_build_object('name', new.name, 'membership', new.membership, 'tier', new.tier, 'test', new.is_sandbox));
  else
    if new.tier is distinct from old.tier then
      perform public._jex_log('level_changed', new.code, null, new.suspension_reason,
        jsonb_build_object('from', old.tier, 'to', new.tier));
    end if;
    if new.is_sandbox is distinct from old.is_sandbox then
      perform public._jex_log(case when new.is_sandbox then 'marked_test' else 'made_live' end, new.code, null, null);
    end if;
  end if;
  return null;
end $$;
create trigger nations_log after insert or update on public.nations
  for each row execute function public._jex_log_nation();

create function public._jex_log_pool() returns trigger
language plpgsql security definer set search_path = '' as $$
declare v_code text;
begin
  if current_setting('jex.purge', true) = 'on' then return null; end if;
  select code into v_code from public.currencies where id = new.currency_id;
  if tg_op = 'INSERT' then
    perform public._jex_log('jar_opened', (select n.code from public.currencies c join public.nations n on n.id = c.nation_id where c.id = new.currency_id),
      v_code, null, jsonb_build_object('size', public._jex_jar_size_text(new.set_currency, new.starting_cwu, v_code,
        (select decimals from public.currencies where id = new.currency_id)), 'fee', (new.fee_bps::numeric / 100) || '%'));
  elsif new.status is distinct from old.status then
    perform public._jex_log(case when new.status = 'paused' then 'jar_paused' else 'jar_reopened' end, null, v_code, new.paused_reason);
  end if;
  return null;
end $$;
create trigger pools_log after insert or update on public.pools
  for each row execute function public._jex_log_pool();

create function public._jex_log_rep() returns trigger
language plpgsql security definer set search_path = '' as $$
declare r public.nation_reps := case when tg_op = 'DELETE' then old else new end;
begin
  if current_setting('jex.purge', true) = 'on' then return null; end if;
  perform public._jex_log(case when tg_op = 'DELETE' then 'rep_removed' else 'rep_added' end,
    (select code from public.nations where id = r.nation_id), null, null,
    jsonb_build_object('email', (select email from auth.users where id = r.user_id)));
  return null;
end $$;
create trigger nation_reps_log after insert or delete on public.nation_reps
  for each row execute function public._jex_log_rep();

-- ---------------------------------------------------------------- test / live

create or replace function public.jex_admin_set_sandbox(p_nation text, p_on boolean) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  n public.nations;
  p public.pools;
begin
  if not public._jex_is_admin() then raise exception 'JEX admins only'; end if;
  if p_on is null then raise exception 'say whether it is a test country'; end if;
  select * into n from public.nations where code = upper(btrim(p_nation)) for update;
  if n.id is null then raise exception 'unknown country'; end if;
  -- Going back to test hides the market; not allowed while trades are outstanding.
  if p_on and not n.is_sandbox then
    select * into p from public.pools where currency_id = (select id from public.currencies where nation_id = n.id);
    if p.id is not null and not public._jex_jar_at_set_size(p.id) then
      raise exception 'the % jar has been traded and isn''t back at its set size, so % can''t go back to test. Restore the jar to its set size first (Admin → Jars).',
        (select code from public.currencies where id = p.currency_id), n.name;
    end if;
  end if;
  update public.nations set is_sandbox = p_on where id = n.id;
  return jsonb_build_object('ok', true, 'is_sandbox', p_on);
end $$;

-- ---------------------------------------------------------------- resize and restore

-- Posts one adjustment entry that moves a jar by (dc currency, dw CWU) against JEX's account
-- at the member bank and the Reserve. Checks the bank and Reserve can cover any increase.
create function public._jex_move_jar(p public.pools, dc bigint, dw bigint, p_memo text) returns uuid
language plpgsql security definer set search_path = '' as $$
declare
  c public.currencies;
  v_bank uuid;
  v_reserve public.accounts;
  v_journal uuid;
  v_block text;
begin
  select * into c from public.currencies where id = p.currency_id;
  select id into v_bank from public.accounts where currency_id = c.id and kind = 'member_bank';
  select * into v_reserve from public.accounts a where a.kind = 'cwu_reserve' for update;
  if dc > 0 then
    v_block := public._jex_listing_blocker(c.nation_id, dc);
    if v_block is not null then raise exception 'can''t add % to the jar: %', c.code, v_block; end if;
  end if;
  if dw > 0 and v_reserve.balance < dw then raise exception 'the Reserve doesn''t have that much CWU left'; end if;
  insert into public.journal_entries (kind, memo) values ('adjustment', p_memo) returning id into v_journal;
  if dc <> 0 then
    insert into public.postings (journal_id, account_id, amount) values
      (v_journal, v_bank, -dc), (v_journal, p.currency_account_id, dc);
  end if;
  if dw <> 0 then
    insert into public.postings (journal_id, account_id, amount) values
      (v_journal, v_reserve.id, -dw), (v_journal, p.cwu_account_id, dw);
  end if;
  return v_journal;
end $$;

create function public.jex_admin_resize_pool(p_currency text, p_currency_amount numeric, p_cwu numeric, p_reason text) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  c public.currencies;
  p public.pools;
  v_amt bigint;
  v_cwu bigint;
  v_journal uuid;
begin
  if not public._jex_is_admin() then raise exception 'JEX admins only'; end if;
  if char_length(btrim(coalesce(p_reason, ''))) < 5 then raise exception 'write a short reason (at least 5 characters)'; end if;
  select * into c from public.currencies where code = upper(btrim(p_currency)) and not is_cwu;
  select * into p from public.pools where currency_id = c.id for update;
  if p.id is null then raise exception 'that jar doesn''t exist'; end if;
  if not public._jex_jar_at_set_size(p.id) then
    raise exception 'the % jar has been traded and isn''t at its set size; restore it before changing its size', c.code;
  end if;
  if p_currency_amount is null or p_currency_amount <= 0 or p_cwu is null or p_cwu <= 0 then
    raise exception 'both amounts must be more than 0';
  end if;
  if p_currency_amount * power(10, c.decimals) <> trunc(p_currency_amount * power(10, c.decimals)) then
    raise exception '% has % decimal places', c.code, c.decimals;
  end if;
  if p_cwu * 1000000 <> trunc(p_cwu * 1000000) then raise exception 'CWU has 6 decimal places'; end if;
  v_amt := (p_currency_amount * power(10, c.decimals))::bigint;
  v_cwu := (p_cwu * 1000000)::bigint;
  if v_cwu > 1000000::bigint * 1000000 then raise exception 'a jar can hold at most 1,000,000 starting CWU'; end if;
  if v_amt = p.set_currency and v_cwu = p.starting_cwu then raise exception 'that is already the jar''s size'; end if;
  v_journal := public._jex_move_jar(p, v_amt - p.set_currency, v_cwu - p.starting_cwu,
                                    'Resize the ' || c.code || ' jar: ' || btrim(p_reason));
  update public.pools set set_currency = v_amt, starting_cwu = v_cwu where id = p.id;
  perform public._jex_log('jar_resized', (select code from public.nations where id = c.nation_id), c.code, p_reason,
    jsonb_build_object('from', public._jex_jar_size_text(p.set_currency, p.starting_cwu, c.code, c.decimals),
                       'to', public._jex_jar_size_text(v_amt, v_cwu, c.code, c.decimals)), v_journal);
  return jsonb_build_object('ok', true, 'journal', v_journal);
end $$;

create function public.jex_admin_restore_pool(p_currency text, p_reason text) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  c public.currencies;
  p public.pools;
  ca bigint;
  wa bigint;
  v_journal uuid;
begin
  if not public._jex_is_admin() then raise exception 'JEX admins only'; end if;
  if char_length(btrim(coalesce(p_reason, ''))) < 5 then raise exception 'write a short reason (at least 5 characters)'; end if;
  select * into c from public.currencies where code = upper(btrim(p_currency)) and not is_cwu;
  select * into p from public.pools where currency_id = c.id for update;
  if p.id is null then raise exception 'that jar doesn''t exist'; end if;
  select balance into ca from public.accounts where id = p.currency_account_id for update;
  select balance into wa from public.accounts where id = p.cwu_account_id for update;
  if ca = p.set_currency and wa = p.starting_cwu then raise exception 'the % jar is already at its set size', c.code; end if;
  v_journal := public._jex_move_jar(p, p.set_currency - ca, p.starting_cwu - wa,
                                    'Restore the ' || c.code || ' jar to its set size: ' || btrim(p_reason));
  perform public._jex_log('jar_restored', (select code from public.nations where id = c.nation_id), c.code, p_reason,
    jsonb_build_object('from', public._jex_jar_size_text(ca, wa, c.code, c.decimals),
                       'to', public._jex_jar_size_text(p.set_currency, p.starting_cwu, c.code, c.decimals)), v_journal);
  return jsonb_build_object('ok', true, 'journal', v_journal);
end $$;

-- ---------------------------------------------------------------- admin ledger

-- Journal entries, newest first, with their postings. Filter by currency code and kind;
-- page with p_before (the created_at of the last entry shown).
create function public.jex_admin_ledger(p_currency text default null, p_kind text default null,
                                        p_before timestamptz default null, p_limit int default 50) returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare v_cur uuid;
begin
  if not public._jex_is_admin() then raise exception 'JEX admins only'; end if;
  if nullif(btrim(coalesce(p_currency, '')), '') is not null then
    select id into v_cur from public.currencies where code = upper(btrim(p_currency));
    if v_cur is null then raise exception 'unknown currency'; end if;
  end if;
  return coalesce((
    select jsonb_agg(e order by (e ->> 'created_at')::timestamptz desc)
      from (
        select jsonb_build_object(
                 'id', j.id, 'kind', j.kind, 'memo', j.memo, 'created_at', j.created_at, 'reverses', j.reverses,
                 'postings', (select jsonb_agg(jsonb_build_object(
                                'account', a.label, 'account_kind', a.kind, 'currency', c.code, 'decimals', c.decimals,
                                'amount', po.amount::text) order by po.id)
                                from public.postings po join public.accounts a on a.id = po.account_id
                                join public.currencies c on c.id = a.currency_id where po.journal_id = j.id)) e
          from public.journal_entries j
         where (p_kind is null or p_kind = '' or j.kind = p_kind)
           and (p_before is null or j.created_at < p_before)
           and (v_cur is null or exists (
                 select 1 from public.postings po
                   join public.accounts a on a.id = po.account_id
                   left join public.pools pl on pl.cwu_account_id = a.id
                  where po.journal_id = j.id and (a.currency_id = v_cur or pl.currency_id = v_cur)))
         order by j.created_at desc
         limit least(greatest(coalesce(p_limit, 50), 1), 200)) t), '[]'::jsonb);
end $$;

create function public.jex_admin_accounts() returns jsonb
language plpgsql stable security definer set search_path = '' as $$
begin
  if not public._jex_is_admin() then raise exception 'JEX admins only'; end if;
  return coalesce((
    select jsonb_agg(jsonb_build_object(
             'label', a.label, 'kind', a.kind, 'currency', c.code, 'decimals', c.decimals,
             'balance', a.balance::text, 'locked', a.locked,
             'nation', coalesce(n.code, fn.code, pn.code), 'is_sandbox', coalesce(n.is_sandbox, fn.is_sandbox, pn.is_sandbox, false),
             'entries', (select count(*) from public.postings po where po.account_id = a.id))
           order by c.is_cwu desc, c.code, a.kind, a.label)
      from public.accounts a
      join public.currencies c on c.id = a.currency_id
      left join public.nations n on n.id = c.nation_id
      left join public.nations fn on fn.id = a.for_nation_id
      left join public.pools pl on pl.cwu_account_id = a.id
      left join public.currencies pc on pc.id = pl.currency_id
      left join public.nations pn on pn.id = pc.nation_id
     where a.kind <> 'cwu_genesis'), '[]'::jsonb);
end $$;

create function public.jex_admin_activity(p_before bigint default null, p_limit int default 50) returns jsonb
language plpgsql stable security definer set search_path = '' as $$
begin
  if not public._jex_is_admin() then raise exception 'JEX admins only'; end if;
  return coalesce((
    select jsonb_agg(jsonb_build_object(
             'id', x.id, 'at', x.at, 'who', x.actor_email, 'action', x.action, 'nation', x.nation_code,
             'currency', x.currency_code, 'reason', x.reason, 'details', x.details, 'journal', x.journal_id)
           order by x.id desc)
      from (select * from public.jex_admin_actions
             where p_before is null or id < p_before
             order by id desc limit least(greatest(coalesce(p_limit, 50), 1), 200)) x), '[]'::jsonb);
end $$;

-- ---------------------------------------------------------------- currency pictures

create table public.currency_logos (
  currency_id uuid primary key references public.currencies(id),
  mime        text not null check (mime in ('image/png', 'image/jpeg', 'image/webp', 'image/gif')),
  data        bytea not null check (octet_length(data) between 16 and 262144),
  updated_by  uuid,
  updated_at  timestamptz not null default now()
);
alter table public.currency_logos enable row level security;

-- p_data is base64. The image type is checked from the file's first bytes, not trusted.
create function public.jex_country_set_logo(p_code text, p_data text) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  n public.nations := public._jex_nation_for(p_code);
  c public.currencies;
  v bytea;
  v_mime text;
begin
  select * into c from public.currencies where nation_id = n.id;
  if c.id is null then raise exception 'the country has no currency yet'; end if;
  begin
    v := decode(p_data, 'base64');
  exception when others then
    raise exception 'that file couldn''t be read';
  end;
  if octet_length(v) > 262144 then raise exception 'the picture must be 256 KB or smaller'; end if;
  v_mime := case
    when substring(v from 1 for 8) = '\x89504e470d0a1a0a'::bytea then 'image/png'
    when substring(v from 1 for 3) = '\xffd8ff'::bytea then 'image/jpeg'
    when substring(v from 1 for 4) = '\x52494646'::bytea and substring(v from 9 for 4) = '\x57454250'::bytea then 'image/webp'
    when substring(v from 1 for 4) = '\x47494638'::bytea then 'image/gif'
  end;
  if v_mime is null then raise exception 'use a PNG, JPEG, WebP or GIF picture'; end if;
  insert into public.currency_logos (currency_id, mime, data, updated_by)
  values (c.id, v_mime, v, auth.uid())
  on conflict (currency_id) do update set mime = excluded.mime, data = excluded.data,
         updated_by = excluded.updated_by, updated_at = now();
  return jsonb_build_object('ok', true);
end $$;

-- Who may see a currency's picture: anyone for live countries; for test countries only
-- JEX admins and the people who manage that country.
create function public._jex_currency_visible(p_currency uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.currencies c join public.nations n on n.id = c.nation_id
                  where c.id = p_currency and (not n.is_sandbox or public._jex_can_manage_nation(n.id)));
$$;

create function public.currency_logo(p_code text) returns jsonb
language sql stable security definer set search_path = '' as $$
  select jsonb_build_object('mime', l.mime, 'data', encode(l.data, 'base64'), 'updated_at', l.updated_at)
    from public.currency_logos l join public.currencies c on c.id = l.currency_id
   where c.code = upper(btrim(coalesce(p_code, ''))) and public._jex_currency_visible(c.id);
$$;

-- { "JFJ": <version>, ... } for the currencies with a picture the caller may see.
create function public.currency_logo_versions() returns jsonb
language sql stable security definer set search_path = '' as $$
  select coalesce(jsonb_object_agg(c.code, (extract(epoch from l.updated_at) * 1000)::bigint), '{}'::jsonb)
    from public.currency_logos l join public.currencies c on c.id = l.currency_id
   where public._jex_currency_visible(c.id);
$$;

-- ---------------------------------------------------------------- country view

-- "jp•••@gmail.com": enough to recognise a colleague, not enough to copy.
create function public._jex_mask_email(p text) returns text
language sql immutable set search_path = '' as $$
  select case when p is null or position('@' in p) = 0 then null
              else left(split_part(p, '@', 1), 2) || '•••@' || split_part(p, '@', 2) end;
$$;

create or replace function public.jex_country(p_code text) returns jsonb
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
    'logo_v', (select (extract(epoch from updated_at) * 1000)::bigint from public.currency_logos where currency_id = c.id),
    'jar', (select jsonb_build_object('status', p.status, 'paused_reason', p.paused_reason, 'fee_bps', p.fee_bps,
                                      'currency_reserve', ca.balance::text, 'cwu_reserve', wa.balance::text,
                                      'starting_cwu', p.starting_cwu::text, 'set_currency', p.set_currency::text,
                                      'at_set_size', ca.balance = p.set_currency and wa.balance = p.starting_cwu,
                                      'opened_at', p.opened_at)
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
    -- Representatives are shown masked; your own login shows as "you".
    'reps', coalesce((select jsonb_agg(case when r.user_id = auth.uid() then 'you' else public._jex_mask_email(u.email) end
                                       order by (r.user_id = auth.uid()) desc, u.email)
                        from public.nation_reps r join auth.users u on u.id = r.user_id where r.nation_id = n.id), '[]'::jsonb)
  );
end $$;

-- ---------------------------------------------------------------- admin exchange view

create or replace function public.jex_admin_exchange() returns jsonb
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
               'has_pool', p.id is not null,
               'jar_traded', p.id is not null and not public._jex_jar_at_set_size(p.id),
               'has_bank', exists (select 1 from bank.accounts b where b.nation_id = n.id and b.kind = 'issuance'),
               'governors', coalesce((select jsonb_agg(u.email order by u.email) from bank.staff s
                                        join auth.users u on u.id = s.user_id
                                       where s.nation_id = n.id and s.role = 'governor'), '[]'::jsonb)
             ) order by n.name)
        from public.nations n
        left join public.currencies c on c.nation_id = n.id
        left join public.pools p on p.currency_id = c.id), '[]'::jsonb),
    'markets', coalesce((
      select jsonb_agg(jsonb_build_object(
               'code', c.code, 'name', c.name, 'symbol', c.symbol, 'decimals', c.decimals,
               'nation_code', n.code, 'nation_name', n.name, 'tier', n.tier, 'is_sandbox', n.is_sandbox,
               'status', p.status, 'paused_reason', p.paused_reason, 'fee_bps', p.fee_bps,
               'currency_reserve', ca.balance::text, 'cwu_reserve', wa.balance::text,
               'starting_cwu', p.starting_cwu::text, 'set_currency', p.set_currency::text,
               'at_set_size', ca.balance = p.set_currency and wa.balance = p.starting_cwu,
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

-- ---------------------------------------------------------------- grants

do $$
declare f text;
begin
  foreach f in array array['_pool_set_size()', '_jex_jar_at_set_size(uuid)',
                           '_jex_log(text,text,text,text,jsonb,uuid)', '_jex_log_nation()', '_jex_log_pool()', '_jex_log_rep()',
                           '_jex_move_jar(public.pools,bigint,bigint,text)', '_jex_currency_visible(uuid)',
                           '_jex_mask_email(text)', '_jex_jar_size_text(bigint,bigint,text,integer)'] loop
    execute format('revoke all on function public.%s from public, anon, authenticated', f);
  end loop;
  foreach f in array array['jex_admin_resize_pool(text,numeric,numeric,text)', 'jex_admin_restore_pool(text,text)',
                           'jex_admin_ledger(text,text,timestamptz,integer)', 'jex_admin_accounts()',
                           'jex_admin_activity(bigint,integer)', 'jex_country_set_logo(text,text)'] loop
    execute format('revoke all on function public.%s from public, anon', f);
    execute format('grant execute on function public.%s to authenticated', f);
  end loop;
  foreach f in array array['currency_logo(text)', 'currency_logo_versions()'] loop
    execute format('revoke all on function public.%s from public', f);
    execute format('grant execute on function public.%s to anon, authenticated', f);
  end loop;
end $$;
