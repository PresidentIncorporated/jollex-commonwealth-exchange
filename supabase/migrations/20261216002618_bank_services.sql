-- More banking for hosted banks, on a par with the NBJ and the JCB (without the parts that
-- need a government: companies, shares, state holdings).
--
-- Customers:  ask for another account, to close an account, or for a debit card; freeze
--             and unfreeze their own cards; report a payment to the central bank.
-- Staff:      one queue for requests and reports; cards; monitoring rules that raise alerts
--             on large or unusual payments; a fuller overview.
--
-- Same rules as the rest of schema `bank`: every function resolves the nation and checks the
-- caller for that nation; tables have RLS on and no policies.

-- ================================================================ tables

create table bank.requests (
  id            uuid primary key default gen_random_uuid(),
  nation_id     uuid not null references public.nations(id) on delete cascade,
  customer_id   uuid not null references bank.customers(id) on delete cascade,
  kind          text not null check (kind in ('open_account', 'close_account', 'card')),
  account_kind  text check (account_kind in ('checking', 'savings')),
  account_id    uuid references bank.accounts(id) on delete cascade,
  note          text check (note is null or char_length(note) <= 300),
  status        text not null default 'pending' check (status in ('pending', 'approved', 'declined', 'withdrawn')),
  decision_note text check (decision_note is null or char_length(decision_note) <= 500),
  result        jsonb,
  decided_by    uuid,
  decided_at    timestamptz,
  created_at    timestamptz not null default now(),
  check ((kind = 'open_account') = (account_kind is not null)),
  check ((kind = 'open_account') = (account_id is null))
);
create index requests_queue on bank.requests (nation_id, created_at) where status = 'pending';
create index requests_customer on bank.requests (customer_id, created_at desc);
-- One open request of a kind per account (or per account type).
create unique index requests_one_pending on bank.requests
  (customer_id, kind, coalesce(account_id::text, account_kind)) where status = 'pending';

create table bank.cards (
  id           uuid primary key default gen_random_uuid(),
  nation_id    uuid not null references public.nations(id) on delete cascade,
  customer_id  uuid not null references bank.customers(id) on delete cascade,
  account_id   uuid not null references bank.accounts(id) on delete cascade,
  number       text not null unique check (number ~ '^[0-9]{16}$'),
  name_on_card text not null,
  expires      date not null,
  status       text not null default 'active' check (status in ('active', 'frozen', 'cancelled')),
  frozen_by    text check (frozen_by in ('customer', 'bank')),
  status_reason text,
  created_at   timestamptz not null default now(),
  cancelled_at timestamptz
);
create index cards_account on bank.cards (account_id);
create index cards_nation on bank.cards (nation_id, created_at desc);

create table bank.flags (
  id          uuid primary key default gen_random_uuid(),
  nation_id   uuid not null references public.nations(id) on delete cascade,
  customer_id uuid not null references bank.customers(id) on delete cascade,
  transfer_id bigint not null references bank.transfers(id) on delete cascade,
  reason      text not null check (char_length(reason) between 5 and 500),
  status      text not null default 'open' check (status in ('open', 'resolved', 'withdrawn')),
  resolution  text check (resolution is null or char_length(resolution) <= 500),
  decided_by  uuid,
  decided_at  timestamptz,
  created_at  timestamptz not null default now()
);
create unique index flags_one_open on bank.flags (customer_id, transfer_id) where status = 'open';
create index flags_queue on bank.flags (nation_id, created_at) where status = 'open';

-- Monitoring: one row of thresholds per bank (null = rule off).
create table bank.monitor_settings (
  nation_id     uuid primary key references public.nations(id) on delete cascade,
  large_payment bigint check (large_payment is null or large_payment > 0),
  daily_count   int check (daily_count is null or daily_count > 0),
  daily_volume  bigint check (daily_volume is null or daily_volume > 0),
  updated_by    uuid,
  updated_at    timestamptz not null default now()
);

create table bank.alerts (
  id          uuid primary key default gen_random_uuid(),
  nation_id   uuid not null references public.nations(id) on delete cascade,
  account_id  uuid not null references bank.accounts(id) on delete cascade,
  transfer_id bigint references bank.transfers(id) on delete cascade,
  rule        text not null check (rule in ('large_payment', 'daily_count', 'daily_volume')),
  detail      text not null,
  status      text not null default 'open' check (status in ('open', 'dismissed', 'frozen')),
  note        text,
  decided_by  uuid,
  decided_at  timestamptz,
  created_at  timestamptz not null default now()
);
create index alerts_queue on bank.alerts (nation_id, created_at) where status = 'open';
-- The daily rules raise at most one open alert per account at a time.
create unique index alerts_one_open_daily on bank.alerts (account_id, rule) where status = 'open' and rule <> 'large_payment';

alter table bank.requests enable row level security;
alter table bank.cards enable row level security;
alter table bank.flags enable row level security;
alter table bank.monitor_settings enable row level security;
alter table bank.alerts enable row level security;

-- ================================================================ helpers

-- 16-digit card number with a Luhn check digit, unique.
create function bank._new_card_number() returns text
language plpgsql volatile set search_path = '' as $$
declare
  body text;
  s int;
  d int;
  i int;
  num text;
begin
  loop
    body := '7' || lpad((floor(random() * 1e14))::bigint::text, 14, '0');
    s := 0;
    -- Luhn over the 15 digits, doubling every second digit from the right (the check digit's neighbour first).
    for i in reverse 15 .. 1 loop
      d := substr(body, i, 1)::int;
      if (15 - i) % 2 = 0 then d := d * 2; if d > 9 then d := d - 9; end if; end if;
      s := s + d;
    end loop;
    num := body || ((10 - s % 10) % 10)::text;
    exit when not exists (select 1 from bank.cards where number = num);
  end loop;
  return num;
end $$;

create function bank._card_json(k bank.cards, p_full boolean default false) returns jsonb
language sql stable set search_path = '' as $$
  select jsonb_build_object('id', k.id, 'last4', right(k.number, 4),
    'number', case when p_full then k.number end,
    'name_on_card', k.name_on_card, 'expires', to_char(k.expires, 'MM/YY'), 'status', k.status,
    'frozen_by', k.frozen_by, 'status_reason', k.status_reason, 'created_at', k.created_at,
    'account_id', k.account_id, 'account', (select number from bank.accounts where id = k.account_id))
$$;

create function bank._issue_card(p_nation uuid, p_account uuid) returns bank.cards
language plpgsql set search_path = '' as $$
declare
  a bank.accounts;
  c bank.customers;
  k bank.cards;
begin
  select * into a from bank.accounts where id = p_account and nation_id = p_nation;
  if a.id is null or a.customer_id is null then raise exception 'cards are for customer accounts'; end if;
  if a.status <> 'open' then raise exception 'the account must be open'; end if;
  if (select count(*) from bank.cards where account_id = a.id and status <> 'cancelled') >= 3 then
    raise exception 'an account can have at most 3 cards';
  end if;
  select * into c from bank.customers where id = a.customer_id;
  insert into bank.cards (nation_id, customer_id, account_id, number, name_on_card, expires)
  values (p_nation, c.id, a.id, bank._new_card_number(), upper(left(c.full_name, 26)),
          (date_trunc('month', now()) + interval '4 years 1 month - 1 day')::date)
  returning * into k;
  return k;
end $$;

-- ================================================================ monitoring

create function bank._monitor() returns trigger
language plpgsql security definer set search_path = '' as $$
declare
  m bank.monitor_settings;
  f bank.accounts;
  cur public.currencies;
  v_count int;
  v_volume bigint;
  fmt text := 'FM999,999,999,999,990.999999';
begin
  if new.kind <> 'payment' then return null; end if;
  select * into m from bank.monitor_settings where nation_id = new.nation_id;
  if m.nation_id is null then return null; end if;
  select * into f from bank.accounts where id = new.from_account;
  if f.customer_id is null then return null; end if;
  select * into cur from public.currencies where nation_id = new.nation_id;
  if m.large_payment is not null and new.amount >= m.large_payment then
    insert into bank.alerts (nation_id, account_id, transfer_id, rule, detail)
    values (new.nation_id, f.id, new.id, 'large_payment',
            format('Payment %s of %s %s (rule: %s or more)', new.ref,
              rtrim(rtrim(to_char(new.amount::numeric / power(10, cur.decimals), fmt), '0'), '.'), cur.code,
              rtrim(rtrim(to_char(m.large_payment::numeric / power(10, cur.decimals), fmt), '0'), '.')));
  end if;
  if m.daily_count is not null or m.daily_volume is not null then
    select count(*), coalesce(sum(amount), 0) into v_count, v_volume
      from bank.transfers where from_account = f.id and kind = 'payment' and created_at > now() - interval '24 hours';
    if m.daily_count is not null and v_count > m.daily_count then
      insert into bank.alerts (nation_id, account_id, transfer_id, rule, detail)
      values (new.nation_id, f.id, new.id, 'daily_count',
              format('%s payments out in 24 hours (rule: more than %s)', v_count, m.daily_count))
      on conflict do nothing;
    end if;
    if m.daily_volume is not null and v_volume > m.daily_volume then
      insert into bank.alerts (nation_id, account_id, transfer_id, rule, detail)
      values (new.nation_id, f.id, new.id, 'daily_volume',
              format('%s %s paid out in 24 hours (rule: more than %s)',
                rtrim(rtrim(to_char(v_volume::numeric / power(10, cur.decimals), fmt), '0'), '.'), cur.code,
                rtrim(rtrim(to_char(m.daily_volume::numeric / power(10, cur.decimals), fmt), '0'), '.')))
      on conflict do nothing;
    end if;
  end if;
  return null;
end $$;
create trigger transfers_monitor after insert on bank.transfers
  for each row execute function bank._monitor();

-- ================================================================ customers

-- Everything on the customer's "Cards and requests" page.
create function public.bank_services(p_nation text) returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare
  n public.nations := bank._nation(p_nation);
  c bank.customers := bank._my_customer(n.id);
begin
  if c.id is null or c.status not in ('active', 'frozen') then raise exception 'only customers can do this'; end if;
  return jsonb_build_object(
    'requests', coalesce((select jsonb_agg(jsonb_build_object('id', r.id, 'kind', r.kind, 'account_kind', r.account_kind,
                  'account', a.number, 'note', r.note, 'status', r.status, 'decision_note', r.decision_note,
                  'result', r.result, 'created_at', r.created_at, 'decided_at', r.decided_at) order by r.created_at desc)
                  from (select * from bank.requests where customer_id = c.id order by created_at desc limit 30) r
                  left join bank.accounts a on a.id = r.account_id), '[]'::jsonb),
    'cards', coalesce((select jsonb_agg(bank._card_json(k) order by k.status = 'cancelled', k.created_at desc)
                  from bank.cards k where k.customer_id = c.id), '[]'::jsonb),
    'flags', coalesce((select jsonb_agg(jsonb_build_object('id', f.id, 'ref', t.ref, 'amount', t.amount::text,
                  'reason', f.reason, 'status', f.status, 'resolution', f.resolution,
                  'created_at', f.created_at, 'decided_at', f.decided_at) order by f.created_at desc)
                  from bank.flags f join bank.transfers t on t.id = f.transfer_id
                 where f.customer_id = c.id), '[]'::jsonb));
end $$;

create function public.bank_request(p_nation text, p_kind text, p_account uuid default null,
                                    p_account_kind text default null, p_note text default null) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  n public.nations := bank._nation(p_nation);
  c bank.customers := bank._my_customer(n.id);
  a bank.accounts;
  r bank.requests;
begin
  if c.status is distinct from 'active' then raise exception 'your customer record isn''t active'; end if;
  if p_kind not in ('open_account', 'close_account', 'card') then raise exception 'unknown request'; end if;
  if p_kind = 'open_account' then
    if p_account_kind not in ('checking', 'savings') then raise exception 'choose checking or savings'; end if;
    if (select count(*) from bank.accounts where customer_id = c.id and status <> 'closed') >= 6 then
      raise exception 'you can have at most 6 accounts';
    end if;
  else
    select * into a from bank.accounts where id = p_account and customer_id = c.id;
    if a.id is null then raise exception 'choose one of your accounts'; end if;
    if a.status = 'closed' then raise exception 'that account is closed'; end if;
    if p_kind = 'close_account' and a.balance <> 0 then
      raise exception 'move the money out of the account first (it must be empty to close)';
    end if;
    if p_kind = 'card' and a.status <> 'open' then raise exception 'that account is frozen'; end if;
  end if;
  begin
    insert into bank.requests (nation_id, customer_id, kind, account_kind, account_id, note)
    values (n.id, c.id, p_kind, case when p_kind = 'open_account' then p_account_kind end,
            case when p_kind <> 'open_account' then a.id end, nullif(left(btrim(coalesce(p_note, '')), 300), ''))
    returning * into r;
  exception when unique_violation then
    raise exception 'you already have a request like this waiting';
  end;
  return jsonb_build_object('id', r.id, 'status', r.status);
end $$;

create function public.bank_request_withdraw(p_nation text, p_id uuid) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  n public.nations := bank._nation(p_nation);
  c bank.customers := bank._my_customer(n.id);
begin
  update bank.requests set status = 'withdrawn', decided_at = now()
   where id = p_id and customer_id = c.id and status = 'pending';
  if not found then raise exception 'that request isn''t waiting any more'; end if;
  return jsonb_build_object('ok', true);
end $$;

-- Customers can freeze a card themselves at any time, and unfreeze it if they froze it.
create function public.bank_card_set_frozen(p_nation text, p_card uuid, p_frozen boolean) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  n public.nations := bank._nation(p_nation);
  c bank.customers := bank._my_customer(n.id);
  k bank.cards;
begin
  select * into k from bank.cards where id = p_card and customer_id = c.id for update;
  if k.id is null then raise exception 'card not found'; end if;
  if k.status = 'cancelled' then raise exception 'that card is cancelled'; end if;
  if p_frozen then
    if k.status = 'frozen' then raise exception 'the card is already frozen'; end if;
    update bank.cards set status = 'frozen', frozen_by = 'customer', status_reason = 'Frozen by you' where id = k.id;
  else
    if k.status <> 'frozen' then raise exception 'the card isn''t frozen'; end if;
    if k.frozen_by = 'bank' then raise exception 'the central bank froze this card; contact them to unfreeze it'; end if;
    update bank.cards set status = 'active', frozen_by = null, status_reason = null where id = k.id;
  end if;
  return jsonb_build_object('status', case when p_frozen then 'frozen' else 'active' end);
end $$;

-- The full card number, for its owner only.
create function public.bank_card_reveal(p_nation text, p_card uuid) returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare
  n public.nations := bank._nation(p_nation);
  c bank.customers := bank._my_customer(n.id);
  k bank.cards;
begin
  select * into k from bank.cards where id = p_card and customer_id = c.id and status <> 'cancelled';
  if k.id is null then raise exception 'card not found'; end if;
  return bank._card_json(k, true);
end $$;

-- Report a payment on one of your accounts to the central bank.
create function public.bank_flag(p_nation text, p_transfer bigint, p_reason text) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  n public.nations := bank._nation(p_nation);
  c bank.customers := bank._my_customer(n.id);
  t bank.transfers;
  f bank.flags;
begin
  if c.status not in ('active', 'frozen') then raise exception 'only customers can do this'; end if;
  select * into t from bank.transfers where id = p_transfer and nation_id = n.id
     and (from_account in (select id from bank.accounts where customer_id = c.id)
          or to_account in (select id from bank.accounts where customer_id = c.id));
  if t.id is null then raise exception 'that payment isn''t on one of your accounts'; end if;
  if char_length(btrim(coalesce(p_reason, ''))) < 5 then raise exception 'say what''s wrong (at least 5 characters)'; end if;
  begin
    insert into bank.flags (nation_id, customer_id, transfer_id, reason)
    values (n.id, c.id, t.id, left(btrim(p_reason), 500)) returning * into f;
  exception when unique_violation then
    raise exception 'you have already reported this payment';
  end;
  return jsonb_build_object('id', f.id);
end $$;

create function public.bank_flag_withdraw(p_nation text, p_id uuid) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  n public.nations := bank._nation(p_nation);
  c bank.customers := bank._my_customer(n.id);
begin
  update bank.flags set status = 'withdrawn', decided_at = now() where id = p_id and customer_id = c.id and status = 'open';
  if not found then raise exception 'that report isn''t open any more'; end if;
  return jsonb_build_object('ok', true);
end $$;

-- An account's payments between two dates (for a statement or CSV download).
create function public.bank_statement(p_nation text, p_account uuid, p_from date, p_to date) returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare
  n public.nations := bank._nation(p_nation);
  c bank.customers := bank._my_customer(n.id);
  a bank.accounts;
begin
  select * into a from bank.accounts where id = p_account and customer_id = c.id and nation_id = n.id;
  if a.id is null or c.status not in ('active', 'frozen') then raise exception 'account not found'; end if;
  if p_from is null or p_to is null or p_to < p_from then raise exception 'choose a start and end date'; end if;
  return jsonb_build_object(
    'account', bank._account_json(a),
    'holder', c.full_name,
    'transfers', coalesce((select jsonb_agg(jsonb_build_object(
        'ref', t.ref, 'kind', t.kind, 'created_at', t.created_at, 'note', t.note,
        'direction', case when t.to_account = a.id then 'in' else 'out' end,
        'amount', t.amount::text,
        'other_number', case when t.to_account = a.id then fa.number else ta.number end,
        'other_name', case when t.to_account = a.id then bank._party_name(t.from_account) else bank._party_name(t.to_account) end)
        order by t.id)
        from bank.transfers t
        join bank.accounts fa on fa.id = t.from_account
        join bank.accounts ta on ta.id = t.to_account
       where (t.from_account = a.id or t.to_account = a.id)
         and t.created_at >= p_from and t.created_at < p_to + 1), '[]'::jsonb),
    -- Balance before the first day: today's balance minus everything since.
    'opening', (a.balance - coalesce((select sum(case when t.to_account = a.id then t.amount else -t.amount end)
                 from bank.transfers t where (t.from_account = a.id or t.to_account = a.id) and t.created_at >= p_from), 0))::text);
end $$;

-- ================================================================ staff

-- The console's queues: requests, reports and alerts waiting, with what's needed to decide.
create function public.cb_queues(p_nation text) returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare n public.nations := bank._nation(p_nation);
begin
  perform bank._require_staff(n.id, 'viewer');
  return jsonb_build_object(
    'requests', coalesce((select jsonb_agg(jsonb_build_object('id', r.id, 'kind', r.kind, 'account_kind', r.account_kind,
                  'account', a.number, 'account_id', a.id, 'balance', a.balance::text, 'note', r.note, 'created_at', r.created_at,
                  'customer_id', c.id, 'customer', c.full_name, 'cards', (select count(*) from bank.cards k where k.account_id = a.id and k.status <> 'cancelled'))
                  order by r.created_at)
                  from bank.requests r join bank.customers c on c.id = r.customer_id
                  left join bank.accounts a on a.id = r.account_id
                 where r.nation_id = n.id and r.status = 'pending'), '[]'::jsonb),
    'flags', coalesce((select jsonb_agg(jsonb_build_object('id', f.id, 'reason', f.reason, 'created_at', f.created_at,
                  'customer_id', c.id, 'customer', c.full_name, 'ref', t.ref, 'amount', t.amount::text, 'kind', t.kind,
                  'note', t.note, 'paid_at', t.created_at, 'from_number', fa.number, 'to_number', ta.number,
                  'from_name', coalesce(fc.full_name, bank._party_name(fa.id)), 'to_name', coalesce(tc.full_name, bank._party_name(ta.id)),
                  'reversed', exists (select 1 from bank.transfers x where x.reverses = t.id)) order by f.created_at)
                  from bank.flags f join bank.customers c on c.id = f.customer_id
                  join bank.transfers t on t.id = f.transfer_id
                  join bank.accounts fa on fa.id = t.from_account left join bank.customers fc on fc.id = fa.customer_id
                  join bank.accounts ta on ta.id = t.to_account left join bank.customers tc on tc.id = ta.customer_id
                 where f.nation_id = n.id and f.status = 'open'), '[]'::jsonb),
    'alerts', coalesce((select jsonb_agg(jsonb_build_object('id', al.id, 'rule', al.rule, 'detail', al.detail,
                  'created_at', al.created_at, 'account', a.number, 'account_id', a.id, 'account_status', a.status,
                  'customer_id', c.id, 'customer', c.full_name, 'ref', t.ref) order by al.created_at)
                  from bank.alerts al join bank.accounts a on a.id = al.account_id
                  left join bank.customers c on c.id = a.customer_id
                  left join bank.transfers t on t.id = al.transfer_id
                 where al.nation_id = n.id and al.status = 'open'), '[]'::jsonb),
    'monitor', (select to_jsonb(m) - 'nation_id' - 'updated_by' from bank.monitor_settings m where m.nation_id = n.id),
    'recent', coalesce((select jsonb_agg(x order by x ->> 'at' desc) from (select x from (
        select jsonb_build_object('what', 'request', 'kind', r.kind, 'status', r.status, 'customer', c.full_name,
                                  'note', r.decision_note, 'at', r.decided_at) x
          from bank.requests r join bank.customers c on c.id = r.customer_id
         where r.nation_id = n.id and r.status in ('approved', 'declined') and r.decided_at > now() - interval '30 days'
        union all
        select jsonb_build_object('what', 'report', 'kind', 'flag', 'status', f.status, 'customer', c.full_name,
                                  'note', f.resolution, 'at', f.decided_at)
          from bank.flags f join bank.customers c on c.id = f.customer_id
         where f.nation_id = n.id and f.status = 'resolved' and f.decided_at > now() - interval '30 days'
        ) u order by x ->> 'at' desc limit 30) s), '[]'::jsonb));
end $$;

create function public.cb_request_decide(p_nation text, p_id uuid, p_approve boolean, p_note text default null) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  n public.nations := bank._nation(p_nation);
  r bank.requests;
  c bank.customers;
  a bank.accounts;
  k bank.cards;
  v_result jsonb;
  v_note text := nullif(btrim(coalesce(p_note, '')), '');
begin
  perform bank._require_staff(n.id, 'officer');
  select * into r from bank.requests where id = p_id and nation_id = n.id for update;
  if r.id is null then raise exception 'request not found'; end if;
  if r.status <> 'pending' then raise exception 'this request was already decided'; end if;
  select * into c from bank.customers where id = r.customer_id;
  if c.user_id = auth.uid() then raise exception 'you can''t decide your own request'; end if;
  if not p_approve then
    v_note := bank._check_reason(p_note);
  else
    if c.status <> 'active' then raise exception 'the customer isn''t active'; end if;
    if r.kind = 'open_account' then
      a := bank._open_account(n.id, c.id, r.account_kind);
      v_result := jsonb_build_object('account', a.number);
    elsif r.kind = 'close_account' then
      select * into a from bank.accounts where id = r.account_id for update;
      if a.balance <> 0 then raise exception 'the account still has money in it; it must be empty to close'; end if;
      update bank.accounts set status = 'closed', status_reason = coalesce(v_note, 'Closed at the customer''s request'), closed_at = now()
       where id = a.id;
      update bank.cards set status = 'cancelled', cancelled_at = now(), status_reason = 'Account closed'
       where account_id = a.id and status <> 'cancelled';
      v_result := jsonb_build_object('account', a.number);
    else
      k := bank._issue_card(n.id, r.account_id);
      v_result := jsonb_build_object('card', right(k.number, 4));
    end if;
  end if;
  update bank.requests set status = case when p_approve then 'approved' else 'declined' end,
         decision_note = v_note, result = v_result, decided_by = auth.uid(), decided_at = now()
   where id = r.id;
  perform bank._log(n.id, (case when p_approve then 'approve_' else 'decline_' end) || r.kind, c.id::text, v_note, v_result);
  return jsonb_build_object('status', case when p_approve then 'approved' else 'declined' end, 'result', v_result);
end $$;

create function public.cb_flag_resolve(p_nation text, p_id uuid, p_resolution text) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  n public.nations := bank._nation(p_nation);
  f bank.flags;
  v_note text := bank._check_reason(p_resolution);
begin
  perform bank._require_staff(n.id, 'officer');
  select * into f from bank.flags where id = p_id and nation_id = n.id for update;
  if f.id is null or f.status <> 'open' then raise exception 'that report isn''t open'; end if;
  if (select user_id from bank.customers where id = f.customer_id) = auth.uid() then
    raise exception 'you can''t resolve your own report';
  end if;
  update bank.flags set status = 'resolved', resolution = v_note, decided_by = auth.uid(), decided_at = now() where id = f.id;
  perform bank._log(n.id, 'resolve_report', f.customer_id::text, v_note,
                    jsonb_build_object('transfer', (select ref from bank.transfers where id = f.transfer_id)));
  return jsonb_build_object('ok', true);
end $$;

-- Dismiss an alert, or freeze the account it's about.
create function public.cb_alert_decide(p_nation text, p_id uuid, p_action text, p_note text) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  n public.nations := bank._nation(p_nation);
  al bank.alerts;
  v_note text := bank._check_reason(p_note);
begin
  perform bank._require_staff(n.id, 'officer');
  if p_action not in ('dismiss', 'freeze') then raise exception 'choose dismiss or freeze'; end if;
  select * into al from bank.alerts where id = p_id and nation_id = n.id for update;
  if al.id is null or al.status <> 'open' then raise exception 'that alert isn''t open'; end if;
  if p_action = 'freeze' then
    update bank.accounts set status = 'frozen', status_reason = v_note where id = al.account_id and status = 'open';
  end if;
  update bank.alerts set status = case when p_action = 'freeze' then 'frozen' else 'dismissed' end,
         note = v_note, decided_by = auth.uid(), decided_at = now() where id = al.id;
  perform bank._log(n.id, 'alert_' || p_action, (select customer_id::text from bank.accounts where id = al.account_id), v_note,
                    jsonb_build_object('rule', al.rule, 'account', (select number from bank.accounts where id = al.account_id)));
  return jsonb_build_object('ok', true);
end $$;

-- Governors set the monitoring thresholds (whole units; empty = rule off).
create function public.cb_monitor_set(p_nation text, p_large numeric, p_daily_count int, p_daily_volume numeric) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  n public.nations := bank._nation(p_nation);
  cur public.currencies := bank._currency(n.id);
begin
  perform bank._require_staff(n.id, 'governor');
  if p_daily_count is not null and p_daily_count < 1 then raise exception 'the number of payments must be at least 1'; end if;
  insert into bank.monitor_settings (nation_id, large_payment, daily_count, daily_volume, updated_by, updated_at)
  values (n.id,
          case when p_large is null then null else bank._to_minor(p_large, cur.decimals) end,
          p_daily_count,
          case when p_daily_volume is null then null else bank._to_minor(p_daily_volume, cur.decimals) end,
          auth.uid(), now())
  on conflict (nation_id) do update set large_payment = excluded.large_payment, daily_count = excluded.daily_count,
         daily_volume = excluded.daily_volume, updated_by = excluded.updated_by, updated_at = now();
  perform bank._log(n.id, 'set_monitoring', null, null,
                    jsonb_build_object('large_payment', p_large, 'daily_count', p_daily_count, 'daily_volume', p_daily_volume));
  return jsonb_build_object('ok', true);
end $$;

create function public.cb_cards(p_nation text, p_search text default null) returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare n public.nations := bank._nation(p_nation);
begin
  perform bank._require_staff(n.id, 'viewer');
  return coalesce((select jsonb_agg(bank._card_json(k) || jsonb_build_object('customer_id', c.id, 'customer', c.full_name)
                     order by k.status = 'cancelled', k.created_at desc)
                     from bank.cards k join bank.customers c on c.id = k.customer_id
                    where k.nation_id = n.id
                      and (p_search is null or c.full_name ilike '%' || p_search || '%' or right(k.number, 4) = btrim(p_search)
                           or exists (select 1 from bank.accounts a where a.id = k.account_id and a.number ilike '%' || p_search || '%'))
                    limit 300), '[]'::jsonb);
end $$;

create function public.cb_card_issue(p_nation text, p_account_number text) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  n public.nations := bank._nation(p_nation);
  a bank.accounts;
  k bank.cards;
begin
  perform bank._require_staff(n.id, 'officer');
  select * into a from bank.accounts where number = upper(regexp_replace(coalesce(p_account_number, ''), '\s', '', 'g')) and nation_id = n.id;
  if a.id is null then raise exception 'no account with that number at this bank'; end if;
  if (select status from bank.customers where id = a.customer_id) <> 'active' then raise exception 'the customer isn''t active'; end if;
  k := bank._issue_card(n.id, a.id);
  perform bank._log(n.id, 'issue_card', a.customer_id::text, null, jsonb_build_object('account', a.number, 'card', right(k.number, 4)));
  return bank._card_json(k);
end $$;

-- Freeze (bank), unfreeze or cancel a card.
create function public.cb_card_set_status(p_nation text, p_card uuid, p_status text, p_reason text) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  n public.nations := bank._nation(p_nation);
  k bank.cards;
  v_reason text := bank._check_reason(p_reason);
begin
  perform bank._require_staff(n.id, 'officer');
  if p_status not in ('active', 'frozen', 'cancelled') then raise exception 'choose active, frozen or cancelled'; end if;
  select * into k from bank.cards where id = p_card and nation_id = n.id for update;
  if k.id is null then raise exception 'card not found'; end if;
  if k.status = 'cancelled' then raise exception 'a cancelled card can''t change'; end if;
  if k.status = p_status then raise exception 'the card is already %', p_status; end if;
  update bank.cards set status = p_status, status_reason = v_reason,
         frozen_by = case when p_status = 'frozen' then 'bank' end,
         cancelled_at = case when p_status = 'cancelled' then now() end
   where id = k.id;
  perform bank._log(n.id, 'card_' || p_status, k.customer_id::text, v_reason, jsonb_build_object('card', right(k.number, 4)));
  return jsonb_build_object('status', p_status);
end $$;

-- Extra figures for the console overview.
create function public.cb_insights(p_nation text) returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare n public.nations := bank._nation(p_nation);
begin
  perform bank._require_staff(n.id, 'viewer');
  return jsonb_build_object(
    'queues', jsonb_build_object(
      'requests', (select count(*) from bank.requests where nation_id = n.id and status = 'pending'),
      'flags', (select count(*) from bank.flags where nation_id = n.id and status = 'open'),
      'alerts', (select count(*) from bank.alerts where nation_id = n.id and status = 'open')),
    'cards', (select count(*) from bank.cards where nation_id = n.id and status = 'active'),
    'week', (select jsonb_build_object('count', count(*), 'volume', coalesce(sum(amount), 0)::text)
               from bank.transfers where nation_id = n.id and kind = 'payment' and created_at > now() - interval '7 days'),
    'movers', coalesce((select jsonb_agg(x order by (x ->> 'moved')::numeric desc) from (
        select jsonb_build_object('account', a.number, 'customer_id', a.customer_id, 'holder', coalesce(c.full_name, bank._party_name(a.id)),
                 'in', coalesce(sum(t.amount) filter (where t.to_account = a.id), 0)::text,
                 'out', coalesce(sum(t.amount) filter (where t.from_account = a.id), 0)::text,
                 'moved', sum(t.amount)::text) x
          from bank.accounts a
          join bank.transfers t on (t.from_account = a.id or t.to_account = a.id)
                               and t.created_at > now() - interval '7 days' and t.kind in ('payment', 'staff_transfer')
          left join bank.customers c on c.id = a.customer_id
         where a.nation_id = n.id and a.customer_id is not null
         group by a.id, a.number, a.customer_id, c.full_name
         order by sum(t.amount) desc limit 5) s), '[]'::jsonb),
    'largest', coalesce((select jsonb_agg(jsonb_build_object('account', a.number, 'customer_id', a.customer_id,
                   'holder', c.full_name, 'kind', a.kind, 'balance', a.balance::text) order by a.balance desc)
                   from (select * from bank.accounts where nation_id = n.id and customer_id is not null and status <> 'closed'
                          order by balance desc limit 5) a
                   join bank.customers c on c.id = a.customer_id), '[]'::jsonb),
    'frozen', coalesce((select jsonb_agg(jsonb_build_object('account', a.number, 'customer_id', a.customer_id,
                   'holder', c.full_name, 'reason', a.status_reason) order by a.number)
                   from bank.accounts a join bank.customers c on c.id = a.customer_id
                  where a.nation_id = n.id and a.status = 'frozen'), '[]'::jsonb));
end $$;

-- A customer's cards, requests and reports on their console page.
create function public.cb_customer_services(p_nation text, p_id uuid) returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare n public.nations := bank._nation(p_nation);
begin
  perform bank._require_staff(n.id, 'viewer');
  return jsonb_build_object(
    'cards', coalesce((select jsonb_agg(bank._card_json(k) order by k.status = 'cancelled', k.created_at desc)
                 from bank.cards k where k.customer_id = p_id and k.nation_id = n.id), '[]'::jsonb),
    'requests', coalesce((select jsonb_agg(jsonb_build_object('kind', r.kind, 'account_kind', r.account_kind,
                 'account', a.number, 'status', r.status, 'note', r.note, 'decision_note', r.decision_note,
                 'created_at', r.created_at) order by r.created_at desc)
                 from bank.requests r left join bank.accounts a on a.id = r.account_id
                where r.customer_id = p_id and r.nation_id = n.id), '[]'::jsonb),
    'flags', coalesce((select jsonb_agg(jsonb_build_object('ref', t.ref, 'reason', f.reason, 'status', f.status,
                 'resolution', f.resolution, 'created_at', f.created_at) order by f.created_at desc)
                 from bank.flags f join bank.transfers t on t.id = f.transfer_id
                where f.customer_id = p_id and f.nation_id = n.id), '[]'::jsonb));
end $$;

-- ================================================================ grants

revoke all on function bank._new_card_number() from public, anon, authenticated;
revoke all on function bank._card_json(bank.cards, boolean) from public, anon, authenticated;
revoke all on function bank._issue_card(uuid, uuid) from public, anon, authenticated;
revoke all on function bank._monitor() from public, anon, authenticated;

do $$
declare f text;
begin
  foreach f in array array[
    'bank_services(text)', 'bank_request(text,text,uuid,text,text)', 'bank_request_withdraw(text,uuid)',
    'bank_card_set_frozen(text,uuid,boolean)', 'bank_card_reveal(text,uuid)', 'bank_flag(text,bigint,text)',
    'bank_flag_withdraw(text,uuid)', 'bank_statement(text,uuid,date,date)',
    'cb_queues(text)', 'cb_request_decide(text,uuid,boolean,text)', 'cb_flag_resolve(text,uuid,text)',
    'cb_alert_decide(text,uuid,text,text)', 'cb_monitor_set(text,numeric,integer,numeric)', 'cb_cards(text,text)',
    'cb_card_issue(text,text)', 'cb_card_set_status(text,uuid,text,text)', 'cb_insights(text)',
    'cb_customer_services(text,uuid)'
  ] loop
    execute format('revoke all on function public.%s from public, anon', f);
    execute format('grant execute on function public.%s to authenticated', f);
  end loop;
end $$;
