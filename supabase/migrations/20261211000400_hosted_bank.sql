-- Hosted banking: each hosted nation's own bank (citizen accounts, payments) and its
-- central bank console, running on JEX.
--
-- SEPARATION BETWEEN NATIONS
-- * Everything is scoped by nation. A login is only a key; being a customer or a staff
--   member is a separate row for ONE nation (`bank.customers`, `bank.staff`). Signing up
--   at Aurelia's bank creates an Aurelia customer only, which Aurelia's central bank must
--   approve. The same login at another nation's bank has no customer record there, so it
--   sees nothing and can only apply to that nation, which decides for itself.
-- * Staff of one nation can never act on another: every console function resolves the
--   nation first and checks the caller's role for that nation.
-- * Tables live in schema `bank`, which the Data API doesn't expose, with RLS on and no
--   policies. The only way in is the SECURITY DEFINER functions below.
-- * The website also keeps each nation's session separate (its own cookie name and path).
--
-- MONEY
-- * Amounts are bigint minor units of the nation's currency.
-- * Balances change only when a row is added to `bank.transfers` (append-only). Money is
--   created by moving it out of the nation's `issuance` account (the only account allowed
--   to go negative), so the money supply is always minus the issuance balance.
-- * A reversal is a new transfer pointing at the original; nothing is edited or deleted.

create schema bank;
revoke all on schema bank from public;

alter table public.nations
  add column is_sandbox boolean not null default false,
  add column bank_code text not null default 'CB' check (bank_code ~ '^[A-Z0-9]{2,4}$'),
  add column signups_open boolean not null default true;

-- JEX operators: may set up hosted banks and appoint each nation's first governor.
create table public.jex_admins (
  user_id  uuid primary key references auth.users(id) on delete cascade,
  added_at timestamptz not null default now()
);
alter table public.jex_admins enable row level security;

-- ---------------------------------------------------------------- tables

create table bank.staff (
  nation_id uuid not null references public.nations(id),
  user_id   uuid not null references auth.users(id) on delete cascade,
  role      text not null check (role in ('governor', 'officer', 'viewer')),
  added_at  timestamptz not null default now(),
  added_by  uuid,
  primary key (nation_id, user_id)
);

create table bank.customers (
  id          uuid primary key default gen_random_uuid(),
  nation_id   uuid not null references public.nations(id),
  user_id     uuid references auth.users(id) on delete set null,
  full_name   text not null check (length(btrim(full_name)) between 2 and 120),
  email       text,
  national_id text check (national_id is null or length(national_id) <= 60),
  status      text not null default 'pending'
                check (status in ('pending', 'active', 'rejected', 'frozen', 'closed')),
  status_note text check (status_note is null or length(status_note) <= 500),
  created_at  timestamptz not null default now(),
  decided_at  timestamptz,
  decided_by  uuid
);
create unique index customers_one_per_nation on bank.customers (nation_id, user_id) where user_id is not null;

create table bank.accounts (
  id            uuid primary key default gen_random_uuid(),
  nation_id     uuid not null references public.nations(id),
  customer_id   uuid references bank.customers(id),
  number        text not null unique,
  kind          text not null check (kind in ('checking', 'savings', 'treasury', 'issuance', 'jex')),
  status        text not null default 'open' check (status in ('open', 'frozen', 'closed')),
  status_reason text,
  balance       bigint not null default 0,
  created_at    timestamptz not null default now(),
  closed_at     timestamptz,
  check ((kind in ('treasury', 'issuance', 'jex')) = (customer_id is null)),
  check (kind = 'issuance' or balance >= 0)
);
create unique index accounts_one_system_kind on bank.accounts (nation_id, kind) where customer_id is null;
create index accounts_customer on bank.accounts (customer_id);

create table bank.transfers (
  id           bigint generated always as identity primary key,
  ref          text not null unique default ('TX-' || upper(substr(md5(gen_random_uuid()::text), 1, 10))),
  nation_id    uuid not null references public.nations(id),
  from_account uuid not null references bank.accounts(id),
  to_account   uuid not null references bank.accounts(id),
  amount       bigint not null check (amount > 0),
  kind         text not null check (kind in ('payment', 'staff_transfer', 'mint', 'burn', 'reversal')),
  note         text check (note is null or length(note) <= 200),
  reverses     bigint unique references bank.transfers(id),
  created_by   uuid,
  created_at   timestamptz not null default now(),
  check (from_account <> to_account),
  check ((kind = 'reversal') = (reverses is not null))
);
create index transfers_from on bank.transfers (from_account, id desc);
create index transfers_to on bank.transfers (to_account, id desc);
create index transfers_nation on bank.transfers (nation_id, id desc);

-- Central bank actions. Append-only, like the JCB's jcb_actions.
create table bank.actions (
  id         bigint generated always as identity primary key,
  nation_id  uuid not null references public.nations(id),
  staff_user uuid,
  action     text not null,
  target     text,
  reason     text,
  details    jsonb,
  created_at timestamptz not null default now()
);
create index actions_nation on bank.actions (nation_id, id desc);

alter table bank.staff enable row level security;
alter table bank.customers enable row level security;
alter table bank.accounts enable row level security;
alter table bank.transfers enable row level security;
alter table bank.actions enable row level security;

-- ---------------------------------------------------------------- guards

create trigger transfers_append_only before update or delete on bank.transfers
  for each row execute function public._no_change();
create trigger actions_append_only before update or delete on bank.actions
  for each row execute function public._no_change();
create trigger bank_accounts_no_delete before delete on bank.accounts
  for each row execute function public._no_change();

create function bank._guard_account() returns trigger
language plpgsql set search_path = '' as $$
begin
  if new.nation_id <> old.nation_id or new.kind <> old.kind or new.number <> old.number
     or new.customer_id is distinct from old.customer_id then
    raise exception 'account identity can''t change';
  end if;
  if new.balance <> old.balance and pg_trigger_depth() < 2 then
    raise exception 'balances only change through transfers';
  end if;
  return new;
end $$;
create trigger accounts_guard before update on bank.accounts
  for each row execute function bank._guard_account();

-- Applies a transfer to both balances, after checking it.
create function bank._apply_transfer() returns trigger
language plpgsql set search_path = '' as $$
declare
  f bank.accounts;
  t bank.accounts;
begin
  -- Lock both accounts in a fixed order so two transfers can't deadlock.
  perform 1 from bank.accounts where id in (new.from_account, new.to_account) order by id for update;
  select * into f from bank.accounts where id = new.from_account;
  select * into t from bank.accounts where id = new.to_account;
  if f.nation_id <> new.nation_id or t.nation_id <> new.nation_id then
    raise exception 'both accounts must belong to this bank';
  end if;
  if f.status = 'closed' or t.status = 'closed' then
    raise exception 'that account is closed';
  end if;
  if new.kind = 'payment' and (f.status <> 'open' or t.status <> 'open') then
    raise exception 'that account is frozen';
  end if;
  if new.kind = 'mint' and not (f.kind = 'issuance' and t.kind = 'treasury') then
    raise exception 'new money can only go from issuance to the treasury';
  end if;
  if new.kind = 'burn' and not (f.kind = 'treasury' and t.kind = 'issuance') then
    raise exception 'money can only be removed from the treasury';
  end if;
  if new.kind not in ('mint', 'burn', 'reversal') and (f.kind = 'issuance' or t.kind = 'issuance') then
    raise exception 'the issuance account only takes part in creating or removing money';
  end if;
  if f.kind <> 'issuance' and f.balance < new.amount then
    raise exception 'not enough money in the account';
  end if;
  update bank.accounts set balance = balance - new.amount where id = f.id;
  update bank.accounts set balance = balance + new.amount where id = t.id;
  return new;
end $$;
create trigger transfers_apply before insert on bank.transfers
  for each row execute function bank._apply_transfer();

-- ---------------------------------------------------------------- helpers

-- Hosted nation by its 2-letter code (case-insensitive).
create function bank._nation(p_code text) returns public.nations
language plpgsql stable set search_path = '' as $$
declare n public.nations;
begin
  select * into n from public.nations where code = upper(btrim(p_code)) and membership = 'hosted';
  if not found then raise exception 'unknown bank'; end if;
  return n;
end $$;

create function bank._currency(p_nation uuid) returns public.currencies
language sql stable set search_path = '' as $$
  select * from public.currencies where nation_id = p_nation
$$;

-- Whole-unit amount (e.g. 12.50) to minor units; refuses extra decimal places.
create function bank._to_minor(p_amount numeric, p_decimals int) returns bigint
language plpgsql immutable set search_path = '' as $$
declare v numeric;
begin
  if p_amount is null or p_amount <= 0 then raise exception 'enter an amount above zero'; end if;
  v := p_amount * (10::numeric ^ p_decimals);
  if v <> trunc(v) then raise exception 'too many decimal places (at most %)', p_decimals; end if;
  if v > 9000000000000000 then raise exception 'amount is too large'; end if;
  return v::bigint;
end $$;

-- "John-Paul Dinh" -> "John-Paul D." (public names: first name + last initial).
create function bank._public_name(p_full text) returns text
language sql immutable set search_path = '' as $$
  select case
    when p_full is null then null
    when position(' ' in btrim(p_full)) = 0 then btrim(p_full)
    else split_part(btrim(p_full), ' ', 1) || ' ' ||
         upper(left(regexp_replace(btrim(p_full), '^.* ', ''), 1)) || '.'
  end
$$;

-- Account address with ISO 7064 mod 97-10 check digits; same result as
-- formatAddress() in packages/core/src/address.ts.
create function bank._check_digits(p text) returns text
language plpgsql immutable set search_path = '' as $$
declare
  digits text := '';
  ch text;
  r int := 0;
  i int;
begin
  foreach ch in array regexp_split_to_array(upper(p), '') loop
    if ch between 'A' and 'Z' then digits := digits || (ascii(ch) - 55)::text;
    else digits := digits || ch; end if;
  end loop;
  digits := digits || '00';
  for i in 1 .. length(digits) loop
    r := (r * 10 + (ascii(substr(digits, i, 1)) - 48)) % 97;
  end loop;
  return lpad((98 - r)::text, 2, '0');
end $$;

create function bank._new_number(p_nation uuid) returns text
language plpgsql volatile set search_path = '' as $$
declare
  n public.nations;
  num text;
  addr text;
begin
  select * into n from public.nations where id = p_nation;
  loop
    num := lpad((floor(random() * 10000000000))::bigint::text, 10, '0');
    addr := n.code || '-' || n.bank_code || '-' || num || '-' || bank._check_digits(n.code || n.bank_code || num);
    exit when not exists (select 1 from bank.accounts where number = addr);
  end loop;
  return addr;
end $$;

create function bank._role(p_nation uuid) returns text
language sql stable set search_path = '' as $$
  select role from bank.staff where nation_id = p_nation and user_id = auth.uid()
$$;

-- Raises unless the caller is staff of this nation with at least p_min.
create function bank._require_staff(p_nation uuid, p_min text) returns text
language plpgsql stable set search_path = '' as $$
declare
  r text := bank._role(p_nation);
  rank_of constant jsonb := '{"viewer":1,"officer":2,"governor":3}';
begin
  if auth.uid() is null or r is null then raise exception 'central bank staff only'; end if;
  if (rank_of->>r)::int < (rank_of->>p_min)::int then
    raise exception 'this needs the % role', p_min;
  end if;
  return r;
end $$;

create function bank._my_customer(p_nation uuid) returns bank.customers
language sql stable set search_path = '' as $$
  select * from bank.customers where nation_id = p_nation and user_id = auth.uid()
$$;

create function bank._log(p_nation uuid, p_action text, p_target text, p_reason text, p_details jsonb default null)
returns void language sql set search_path = '' as $$
  insert into bank.actions (nation_id, staff_user, action, target, reason, details)
  values (p_nation, auth.uid(), p_action, p_target, p_reason, p_details)
$$;

create function bank._check_reason(p_reason text) returns text
language plpgsql immutable set search_path = '' as $$
begin
  if p_reason is null or length(btrim(p_reason)) < 5 or length(p_reason) > 500 then
    raise exception 'give a reason (5 to 500 characters)';
  end if;
  return btrim(p_reason);
end $$;

-- Account as JSON for its owner or staff.
create function bank._account_json(a bank.accounts) returns jsonb
language sql stable set search_path = '' as $$
  select jsonb_build_object('id', a.id, 'number', a.number, 'kind', a.kind, 'status', a.status,
    'status_reason', a.status_reason, 'balance', a.balance::text, 'created_at', a.created_at)
$$;

-- Name shown for the other side of a payment.
create function bank._party_name(p_account uuid) returns text
language sql stable set search_path = '' as $$
  select case a.kind
           when 'treasury' then 'Central bank treasury'
           when 'issuance' then 'Money issued'
           when 'jex' then 'Jollex Commonwealth Exchange'
           else bank._public_name(c.full_name) end
    from bank.accounts a left join bank.customers c on c.id = a.customer_id
   where a.id = p_account
$$;

-- Transfers touching the given accounts, as seen by their holder.
create function bank._history(p_accounts uuid[], p_limit int, p_before bigint default null) returns jsonb
language sql stable set search_path = '' as $$
  select coalesce(jsonb_agg(x order by (x->>'id')::bigint desc), '[]'::jsonb) from (
    select jsonb_build_object(
      'id', t.id, 'ref', t.ref, 'kind', t.kind, 'amount', t.amount::text, 'note', t.note,
      'created_at', t.created_at,
      'direction', case when t.to_account = any (p_accounts) then 'in' else 'out' end,
      'account', case when t.to_account = any (p_accounts) then ta.number else fa.number end,
      'other_number', case when t.to_account = any (p_accounts) then fa.number else ta.number end,
      'other_name', case when t.to_account = any (p_accounts) then bank._party_name(t.from_account)
                         else bank._party_name(t.to_account) end,
      'reversed', exists (select 1 from bank.transfers r where r.reverses = t.id)
    ) as x
    from bank.transfers t
    join bank.accounts fa on fa.id = t.from_account
    join bank.accounts ta on ta.id = t.to_account
   where (t.from_account = any (p_accounts) or t.to_account = any (p_accounts))
     and (p_before is null or t.id < p_before)
   order by t.id desc
   limit least(greatest(coalesce(p_limit, 50), 1), 200)
  ) s
$$;

create function bank._open_account(p_nation uuid, p_customer uuid, p_kind text) returns bank.accounts
language plpgsql set search_path = '' as $$
declare a bank.accounts;
begin
  insert into bank.accounts (nation_id, customer_id, number, kind)
  values (p_nation, p_customer, bank._new_number(p_nation), p_kind)
  returning * into a;
  return a;
end $$;

-- ---------------------------------------------------------------- public: the bank site

-- What any visitor may see: bank name, currency and theme.
create function public.bank_site(p_nation text) returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare
  n public.nations := bank._nation(p_nation);
  c public.currencies := bank._currency(n.id);
begin
  return jsonb_build_object(
    'nation', jsonb_build_object('code', n.code, 'name', n.name, 'sandbox', n.is_sandbox,
                                 'suspended', n.tier = 'suspended'),
    'currency', case when c.id is null then null else
                jsonb_build_object('code', c.code, 'name', c.name, 'symbol', c.symbol, 'decimals', c.decimals) end,
    'theme', (select theme from public.nation_branding where nation_id = n.id),
    'signups_open', n.signups_open
  );
end $$;

-- The signed-in person's relationship with this one bank.
create function public.bank_me(p_nation text) returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare
  n public.nations := bank._nation(p_nation);
  c bank.customers := bank._my_customer(n.id);
  ids uuid[];
begin
  if auth.uid() is null then raise exception 'sign in first'; end if;
  select coalesce(array_agg(id), '{}') into ids from bank.accounts where customer_id = c.id;
  return jsonb_build_object(
    'staff_role', bank._role(n.id),
    'customer', case when c.id is null then null else jsonb_build_object(
      'id', c.id, 'full_name', c.full_name, 'status', c.status, 'status_note', c.status_note,
      'national_id', c.national_id, 'created_at', c.created_at) end,
    'accounts', case when c.status in ('active', 'frozen') then (
      select coalesce(jsonb_agg(bank._account_json(a) order by a.created_at), '[]'::jsonb)
        from bank.accounts a where a.customer_id = c.id) else '[]'::jsonb end,
    'recent', case when c.status in ('active', 'frozen') then bank._history(ids, 10) else '[]'::jsonb end
  );
end $$;

-- Apply to become a customer of this nation's bank. The central bank decides.
create function public.bank_apply(p_nation text, p_full_name text, p_national_id text default null) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  n public.nations := bank._nation(p_nation);
  c bank.customers := bank._my_customer(n.id);
  v_email text;
begin
  if auth.uid() is null then raise exception 'sign in first'; end if;
  if not n.signups_open then raise exception 'this bank isn''t taking new customers right now'; end if;
  if length(btrim(coalesce(p_full_name, ''))) < 2 then raise exception 'enter your full name'; end if;
  select email into v_email from auth.users where id = auth.uid();
  if c.id is null then
    insert into bank.customers (nation_id, user_id, full_name, email, national_id)
    values (n.id, auth.uid(), btrim(p_full_name), v_email, nullif(btrim(p_national_id), ''))
    returning * into c;
  elsif c.status = 'rejected' then
    update bank.customers set status = 'pending', full_name = btrim(p_full_name),
           national_id = nullif(btrim(p_national_id), ''), status_note = null,
           decided_at = null, decided_by = null, created_at = now()
     where id = c.id returning * into c;
  else
    raise exception 'you have already applied to this bank';
  end if;
  return jsonb_build_object('id', c.id, 'status', c.status);
end $$;

create function public.bank_account_history(p_nation text, p_account uuid, p_before bigint default null) returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare
  n public.nations := bank._nation(p_nation);
  c bank.customers := bank._my_customer(n.id);
  a bank.accounts;
begin
  select * into a from bank.accounts where id = p_account and customer_id = c.id and nation_id = n.id;
  if a.id is null or c.status not in ('active', 'frozen') then raise exception 'account not found'; end if;
  return jsonb_build_object('account', bank._account_json(a), 'transfers', bank._history(array[a.id], 100, p_before));
end $$;

-- Who an account number belongs to, before paying it (public name only).
create function public.bank_lookup(p_nation text, p_number text) returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare
  n public.nations := bank._nation(p_nation);
  c bank.customers := bank._my_customer(n.id);
  a bank.accounts;
begin
  if c.status is distinct from 'active' then raise exception 'only customers can look up accounts'; end if;
  select * into a from bank.accounts
   where number = upper(regexp_replace(p_number, '\s', '', 'g')) and nation_id = n.id
     and status = 'open' and kind in ('checking', 'savings', 'treasury');
  if a.id is null then raise exception 'no open account with that number at this bank'; end if;
  return jsonb_build_object('number', a.number, 'name', bank._party_name(a.id));
end $$;

create function public.bank_send(p_nation text, p_from uuid, p_to_number text, p_amount numeric, p_note text default null)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare
  n public.nations := bank._nation(p_nation);
  c bank.customers := bank._my_customer(n.id);
  cur public.currencies := bank._currency(n.id);
  f bank.accounts;
  t bank.accounts;
  tr bank.transfers;
begin
  if c.status is distinct from 'active' then raise exception 'your customer record isn''t active'; end if;
  if n.tier = 'suspended' then raise exception 'this bank is suspended'; end if;
  select * into f from bank.accounts where id = p_from and customer_id = c.id;
  if f.id is null then raise exception 'choose one of your accounts'; end if;
  select * into t from bank.accounts
   where number = upper(regexp_replace(p_to_number, '\s', '', 'g')) and nation_id = n.id
     and kind in ('checking', 'savings', 'treasury');
  if t.id is null then raise exception 'no account with that number at this bank'; end if;
  insert into bank.transfers (nation_id, from_account, to_account, amount, kind, note, created_by)
  values (n.id, f.id, t.id, bank._to_minor(p_amount, cur.decimals), 'payment',
          nullif(left(btrim(coalesce(p_note, '')), 200), ''), auth.uid())
  returning * into tr;
  return jsonb_build_object('ref', tr.ref, 'amount', tr.amount::text, 'to_name', bank._party_name(t.id));
end $$;

-- ---------------------------------------------------------------- central bank console

create function public.cb_overview(p_nation text) returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare n public.nations := bank._nation(p_nation);
begin
  perform bank._require_staff(n.id, 'viewer');
  return jsonb_build_object(
    'role', bank._role(n.id),
    'customers', (select jsonb_object_agg(status, cnt) from (
        select status, count(*) cnt from bank.customers where nation_id = n.id group by status) s),
    'open_accounts', (select count(*) from bank.accounts where nation_id = n.id
                       and customer_id is not null and status <> 'closed'),
    'money_supply', (select (-balance)::text from bank.accounts where nation_id = n.id and kind = 'issuance'),
    'treasury', (select bank._account_json(a) from bank.accounts a where nation_id = n.id and kind = 'treasury'),
    'customer_money', (select coalesce(sum(balance), 0)::text from bank.accounts
                        where nation_id = n.id and customer_id is not null),
    'day', (select jsonb_build_object('count', count(*), 'volume', coalesce(sum(amount), 0)::text)
              from bank.transfers where nation_id = n.id and kind = 'payment'
               and created_at > now() - interval '24 hours'),
    'pending', (select coalesce(jsonb_agg(jsonb_build_object('id', id, 'full_name', full_name,
                  'created_at', created_at) order by created_at), '[]'::jsonb)
                  from bank.customers where nation_id = n.id and status = 'pending')
  );
end $$;

create function public.cb_customers(p_nation text, p_status text default null, p_search text default null) returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare n public.nations := bank._nation(p_nation);
begin
  perform bank._require_staff(n.id, 'viewer');
  return (select coalesce(jsonb_agg(jsonb_build_object(
      'id', c.id, 'full_name', c.full_name, 'email', c.email, 'national_id', c.national_id,
      'status', c.status, 'status_note', c.status_note, 'created_at', c.created_at,
      'accounts', (select count(*) from bank.accounts a where a.customer_id = c.id and a.status <> 'closed'),
      'balance', (select coalesce(sum(a.balance), 0)::text from bank.accounts a where a.customer_id = c.id)
    ) order by (c.status = 'pending') desc, c.created_at desc), '[]'::jsonb)
    from bank.customers c
   where c.nation_id = n.id
     and (p_status is null or c.status = p_status)
     and (p_search is null or c.full_name ilike '%' || p_search || '%' or c.email ilike '%' || p_search || '%'
          or c.national_id ilike '%' || p_search || '%'
          or exists (select 1 from bank.accounts a where a.customer_id = c.id and a.number ilike '%' || p_search || '%')));
end $$;

create function public.cb_customer(p_nation text, p_id uuid) returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare
  n public.nations := bank._nation(p_nation);
  c bank.customers;
  ids uuid[];
begin
  perform bank._require_staff(n.id, 'viewer');
  select * into c from bank.customers where id = p_id and nation_id = n.id;
  if c.id is null then raise exception 'customer not found'; end if;
  select coalesce(array_agg(id), '{}') into ids from bank.accounts where customer_id = c.id;
  return jsonb_build_object(
    'customer', to_jsonb(c) - 'user_id' - 'decided_by',
    'accounts', (select coalesce(jsonb_agg(bank._account_json(a) order by a.created_at), '[]'::jsonb)
                   from bank.accounts a where a.customer_id = c.id),
    'transfers', bank._history(ids, 50),
    'actions', (select coalesce(jsonb_agg(jsonb_build_object('action', action, 'reason', reason,
                  'created_at', created_at) order by id desc), '[]'::jsonb)
                  from bank.actions where nation_id = n.id and target = c.id::text)
  );
end $$;

create function public.cb_customer_decide(p_nation text, p_id uuid, p_approve boolean, p_note text default null) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  n public.nations := bank._nation(p_nation);
  c bank.customers;
  a bank.accounts;
begin
  perform bank._require_staff(n.id, 'officer');
  select * into c from bank.customers where id = p_id and nation_id = n.id for update;
  if c.id is null then raise exception 'customer not found'; end if;
  if c.status <> 'pending' then raise exception 'this application was already decided'; end if;
  if c.user_id = auth.uid() then raise exception 'you can''t decide your own application'; end if;
  if p_approve then
    update bank.customers set status = 'active', status_note = nullif(btrim(coalesce(p_note, '')), ''),
           decided_at = now(), decided_by = auth.uid() where id = c.id;
    a := bank._open_account(n.id, c.id, 'checking');
    perform bank._log(n.id, 'approve_customer', c.id::text, nullif(btrim(coalesce(p_note, '')), ''),
                      jsonb_build_object('account', a.number));
    return jsonb_build_object('status', 'active', 'account', a.number);
  end if;
  update bank.customers set status = 'rejected', status_note = bank._check_reason(p_note),
         decided_at = now(), decided_by = auth.uid() where id = c.id;
  perform bank._log(n.id, 'reject_customer', c.id::text, btrim(p_note));
  return jsonb_build_object('status', 'rejected');
end $$;

-- Freeze, unfreeze or close a customer. Closing needs every account closed first.
create function public.cb_customer_set_status(p_nation text, p_id uuid, p_status text, p_reason text) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  n public.nations := bank._nation(p_nation);
  c bank.customers;
  v_reason text := bank._check_reason(p_reason);
begin
  perform bank._require_staff(n.id, 'officer');
  if p_status not in ('active', 'frozen', 'closed') then raise exception 'status must be active, frozen or closed'; end if;
  select * into c from bank.customers where id = p_id and nation_id = n.id for update;
  if c.id is null then raise exception 'customer not found'; end if;
  if c.status not in ('active', 'frozen', 'closed') then raise exception 'decide the application first'; end if;
  if c.user_id = auth.uid() then raise exception 'you can''t change your own customer record'; end if;
  if p_status = 'closed' and exists (select 1 from bank.accounts where customer_id = c.id and status <> 'closed') then
    raise exception 'close every account first';
  end if;
  update bank.customers set status = p_status, status_note = v_reason where id = c.id;
  perform bank._log(n.id, 'customer_' || p_status, c.id::text, v_reason);
  return jsonb_build_object('status', p_status);
end $$;

create function public.cb_accounts(p_nation text, p_search text default null) returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare n public.nations := bank._nation(p_nation);
begin
  perform bank._require_staff(n.id, 'viewer');
  return (select coalesce(jsonb_agg(bank._account_json(a) || jsonb_build_object(
      'customer_id', a.customer_id, 'holder', coalesce(c.full_name, bank._party_name(a.id)))
      order by a.customer_id nulls first, a.created_at desc), '[]'::jsonb)
    from bank.accounts a left join bank.customers c on c.id = a.customer_id
   where a.nation_id = n.id
     and (p_search is null or a.number ilike '%' || p_search || '%' or c.full_name ilike '%' || p_search || '%'));
end $$;

create function public.cb_open_account(p_nation text, p_customer uuid, p_kind text) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  n public.nations := bank._nation(p_nation);
  c bank.customers;
  a bank.accounts;
begin
  perform bank._require_staff(n.id, 'officer');
  if p_kind not in ('checking', 'savings') then raise exception 'choose checking or savings'; end if;
  select * into c from bank.customers where id = p_customer and nation_id = n.id;
  if c.id is null then raise exception 'customer not found'; end if;
  if c.status <> 'active' then raise exception 'the customer must be active'; end if;
  a := bank._open_account(n.id, c.id, p_kind);
  perform bank._log(n.id, 'open_account', c.id::text, null, jsonb_build_object('account', a.number, 'kind', p_kind));
  return bank._account_json(a);
end $$;

-- open (unfreeze or restore), frozen, closed (balance must be zero).
create function public.cb_set_account_status(p_nation text, p_account uuid, p_status text, p_reason text) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  n public.nations := bank._nation(p_nation);
  a bank.accounts;
  v_reason text := bank._check_reason(p_reason);
begin
  perform bank._require_staff(n.id, 'officer');
  if p_status not in ('open', 'frozen', 'closed') then raise exception 'status must be open, frozen or closed'; end if;
  select * into a from bank.accounts where id = p_account and nation_id = n.id for update;
  if a.id is null then raise exception 'account not found'; end if;
  if a.customer_id is null then raise exception 'system accounts can''t be changed'; end if;
  if a.status = p_status then raise exception 'the account is already %', p_status; end if;
  if p_status = 'closed' and a.balance <> 0 then raise exception 'the balance must be zero to close an account'; end if;
  if p_status <> 'closed' and exists (select 1 from bank.customers where id = a.customer_id and status = 'closed') then
    raise exception 'the customer is closed';
  end if;
  update bank.accounts set status = p_status, status_reason = v_reason,
         closed_at = case when p_status = 'closed' then now() else null end
   where id = a.id;
  perform bank._log(n.id, case when a.status = 'closed' then 'restore_account' else 'account_' || p_status end,
                    a.customer_id::text, v_reason, jsonb_build_object('account', a.number));
  return jsonb_build_object('number', a.number, 'status', p_status);
end $$;

create function public.cb_transfers(p_nation text, p_search text default null, p_before bigint default null) returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare n public.nations := bank._nation(p_nation);
begin
  perform bank._require_staff(n.id, 'viewer');
  return (select coalesce(jsonb_agg(x order by (x->>'id')::bigint desc), '[]'::jsonb) from (
    select jsonb_build_object('id', t.id, 'ref', t.ref, 'kind', t.kind, 'amount', t.amount::text,
      'note', t.note, 'created_at', t.created_at, 'reverses', r.ref,
      'from_number', fa.number, 'from_name', coalesce(fc.full_name, bank._party_name(fa.id)),
      'to_number', ta.number, 'to_name', coalesce(tc.full_name, bank._party_name(ta.id)),
      'reversed', exists (select 1 from bank.transfers x where x.reverses = t.id)) as x
      from bank.transfers t
      join bank.accounts fa on fa.id = t.from_account left join bank.customers fc on fc.id = fa.customer_id
      join bank.accounts ta on ta.id = t.to_account left join bank.customers tc on tc.id = ta.customer_id
      left join bank.transfers r on r.id = t.reverses
     where t.nation_id = n.id and (p_before is null or t.id < p_before)
       and (p_search is null or t.ref ilike '%' || p_search || '%' or fa.number ilike '%' || p_search || '%'
            or ta.number ilike '%' || p_search || '%' or fc.full_name ilike '%' || p_search || '%'
            or tc.full_name ilike '%' || p_search || '%')
     order by t.id desc limit 100) s);
end $$;

create function public.cb_transfer(p_nation text, p_from_number text, p_to_number text, p_amount numeric, p_reason text)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare
  n public.nations := bank._nation(p_nation);
  cur public.currencies := bank._currency(n.id);
  f bank.accounts;
  t bank.accounts;
  tr bank.transfers;
  v_reason text := bank._check_reason(p_reason);
begin
  perform bank._require_staff(n.id, 'officer');
  select * into f from bank.accounts where number = upper(btrim(p_from_number)) and nation_id = n.id;
  select * into t from bank.accounts where number = upper(btrim(p_to_number)) and nation_id = n.id;
  if f.id is null or t.id is null then raise exception 'both accounts must be at this bank'; end if;
  insert into bank.transfers (nation_id, from_account, to_account, amount, kind, note, created_by)
  values (n.id, f.id, t.id, bank._to_minor(p_amount, cur.decimals), 'staff_transfer', left(v_reason, 200), auth.uid())
  returning * into tr;
  perform bank._log(n.id, 'transfer', tr.ref, v_reason,
                    jsonb_build_object('from', f.number, 'to', t.number, 'amount', tr.amount::text));
  return jsonb_build_object('ref', tr.ref);
end $$;

create function public.cb_reverse(p_nation text, p_ref text, p_reason text) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  n public.nations := bank._nation(p_nation);
  o bank.transfers;
  tr bank.transfers;
  v_reason text := bank._check_reason(p_reason);
begin
  perform bank._require_staff(n.id, 'officer');
  select * into o from bank.transfers where ref = upper(btrim(p_ref)) and nation_id = n.id;
  if o.id is null then raise exception 'transfer not found'; end if;
  if o.kind not in ('payment', 'staff_transfer') then raise exception 'only payments and transfers can be reversed'; end if;
  if exists (select 1 from bank.transfers where reverses = o.id) then raise exception 'already reversed'; end if;
  insert into bank.transfers (nation_id, from_account, to_account, amount, kind, note, reverses, created_by)
  values (n.id, o.to_account, o.from_account, o.amount, 'reversal', left('Reversal of ' || o.ref, 200), o.id, auth.uid())
  returning * into tr;
  perform bank._log(n.id, 'reverse', o.ref, v_reason, jsonb_build_object('reversal', tr.ref));
  return jsonb_build_object('ref', tr.ref);
end $$;

-- Create or remove money. Governors only; always logged with a reason.
create function public.cb_money_supply(p_nation text, p_action text, p_amount numeric, p_reason text) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  n public.nations := bank._nation(p_nation);
  cur public.currencies := bank._currency(n.id);
  iss bank.accounts;
  tre bank.accounts;
  tr bank.transfers;
  v_reason text := bank._check_reason(p_reason);
begin
  perform bank._require_staff(n.id, 'governor');
  if p_action not in ('mint', 'burn') then raise exception 'choose mint or burn'; end if;
  select * into iss from bank.accounts where nation_id = n.id and kind = 'issuance';
  select * into tre from bank.accounts where nation_id = n.id and kind = 'treasury';
  if iss.id is null or tre.id is null then raise exception 'this bank isn''t set up yet'; end if;
  insert into bank.transfers (nation_id, from_account, to_account, amount, kind, note, created_by)
  values (n.id,
          case when p_action = 'mint' then iss.id else tre.id end,
          case when p_action = 'mint' then tre.id else iss.id end,
          bank._to_minor(p_amount, cur.decimals), p_action, left(v_reason, 200), auth.uid())
  returning * into tr;
  perform bank._log(n.id, p_action, tr.ref, v_reason, jsonb_build_object('amount', tr.amount::text));
  return jsonb_build_object('ref', tr.ref,
    'money_supply', (select (-balance)::text from bank.accounts where id = iss.id));
end $$;

create function public.cb_actions(p_nation text, p_before bigint default null) returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare n public.nations := bank._nation(p_nation);
begin
  perform bank._require_staff(n.id, 'viewer');
  return (select coalesce(jsonb_agg(x order by (x->>'id')::bigint desc), '[]'::jsonb) from (
    select jsonb_build_object('id', a.id, 'action', a.action, 'target', a.target, 'reason', a.reason,
             'details', a.details, 'created_at', a.created_at,
             'staff', coalesce((select full_name from bank.customers c
                                 where c.nation_id = n.id and c.user_id = a.staff_user),
                               (select email from auth.users u where u.id = a.staff_user))) as x
      from bank.actions a
     where a.nation_id = n.id and (p_before is null or a.id < p_before)
     order by a.id desc limit 200) s);
end $$;

create function public.cb_staff(p_nation text) returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare n public.nations := bank._nation(p_nation);
begin
  perform bank._require_staff(n.id, 'viewer');
  return (select coalesce(jsonb_agg(jsonb_build_object('user_id', s.user_id, 'email', u.email,
            'role', s.role, 'added_at', s.added_at, 'you', s.user_id = auth.uid())
            order by s.role, u.email), '[]'::jsonb)
            from bank.staff s join auth.users u on u.id = s.user_id
           where s.nation_id = n.id);
end $$;

-- Add, change or remove (p_role null) a staff member by the email they sign in with.
create function public.cb_staff_set(p_nation text, p_email text, p_role text) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  n public.nations := bank._nation(p_nation);
  v_user uuid;
begin
  perform bank._require_staff(n.id, 'governor');
  if p_role is not null and p_role not in ('governor', 'officer', 'viewer') then
    raise exception 'role must be governor, officer or viewer';
  end if;
  select id into v_user from auth.users where lower(email) = lower(btrim(p_email));
  if v_user is null then raise exception 'that person needs to create a login on this bank''s site first'; end if;
  if v_user = auth.uid() then raise exception 'you can''t change your own role'; end if;
  if p_role is null then
    delete from bank.staff where nation_id = n.id and user_id = v_user;
  else
    insert into bank.staff (nation_id, user_id, role, added_by) values (n.id, v_user, p_role, auth.uid())
    on conflict (nation_id, user_id) do update set role = excluded.role;
  end if;
  perform bank._log(n.id, case when p_role is null then 'remove_staff' else 'set_staff' end,
                    v_user::text, null, jsonb_build_object('email', lower(btrim(p_email)), 'role', p_role));
  return jsonb_build_object('ok', true);
end $$;

-- Publish the bank's look. The website validates the theme with validateTheme()
-- before calling this, and validates again before rendering, so a bad theme never shows.
create function public.cb_publish_theme(p_nation text, p_theme jsonb) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  n public.nations := bank._nation(p_nation);
  v_version int;
begin
  perform bank._require_staff(n.id, 'governor');
  if jsonb_typeof(p_theme) <> 'object' or not (p_theme ? 'light' and p_theme ? 'displayName')
     or length(p_theme::text) > 20000 then
    raise exception 'invalid theme';
  end if;
  insert into public.nation_branding (nation_id, theme, updated_by) values (n.id, p_theme, auth.uid())
  on conflict (nation_id) do update set theme = excluded.theme, updated_by = excluded.updated_by
  returning version into v_version;
  perform bank._log(n.id, 'publish_theme', null, null, jsonb_build_object('version', v_version));
  return jsonb_build_object('version', v_version);
end $$;

-- ---------------------------------------------------------------- JEX operators

-- Opens a hosted nation's bank: system accounts (issuance, treasury, JEX) and its
-- first governor, who must already have a login.
create function public.jex_setup_hosted_bank(p_nation text, p_governor_email text) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  n public.nations := bank._nation(p_nation);
  v_user uuid;
  k text;
begin
  if auth.uid() is null or not exists (select 1 from public.jex_admins where user_id = auth.uid()) then
    raise exception 'JEX operators only';
  end if;
  if bank._currency(n.id) is null then raise exception 'add the nation''s currency first'; end if;
  foreach k in array array['issuance', 'treasury', 'jex'] loop
    if not exists (select 1 from bank.accounts where nation_id = n.id and kind = k) then
      insert into bank.accounts (nation_id, number, kind) values (n.id, bank._new_number(n.id), k);
    end if;
  end loop;
  select id into v_user from auth.users where lower(email) = lower(btrim(p_governor_email));
  if v_user is null then raise exception 'the governor needs a login first'; end if;
  insert into bank.staff (nation_id, user_id, role, added_by) values (n.id, v_user, 'governor', auth.uid())
  on conflict (nation_id, user_id) do update set role = 'governor';
  perform bank._log(n.id, 'setup_bank', null, null, jsonb_build_object('governor', lower(btrim(p_governor_email))));
  return jsonb_build_object('ok', true);
end $$;

-- ---------------------------------------------------------------- grants

do $$
declare f text;
begin
  foreach f in array array[
    'bank_me(text)', 'bank_apply(text,text,text)', 'bank_account_history(text,uuid,bigint)',
    'bank_lookup(text,text)', 'bank_send(text,uuid,text,numeric,text)',
    'cb_overview(text)', 'cb_customers(text,text,text)', 'cb_customer(text,uuid)',
    'cb_customer_decide(text,uuid,boolean,text)', 'cb_customer_set_status(text,uuid,text,text)',
    'cb_accounts(text,text)', 'cb_open_account(text,uuid,text)', 'cb_set_account_status(text,uuid,text,text)',
    'cb_transfers(text,text,bigint)', 'cb_transfer(text,text,text,numeric,text)', 'cb_reverse(text,text,text)',
    'cb_money_supply(text,text,numeric,text)', 'cb_actions(text,bigint)', 'cb_staff(text)',
    'cb_staff_set(text,text,text)', 'cb_publish_theme(text,jsonb)', 'jex_setup_hosted_bank(text,text)'
  ] loop
    execute format('revoke all on function public.%s from public, anon', f);
    execute format('grant execute on function public.%s to authenticated', f);
  end loop;
end $$;
revoke all on function public.bank_site(text) from public;
grant execute on function public.bank_site(text) to anon, authenticated;

-- Sandbox nations (used for testing) stay off the public exchange pages.
create or replace function public.exchange_public_snapshot() returns jsonb
language sql stable security definer set search_path = '' as $$
  select jsonb_build_object(
    'generated_at', now(),
    'cwu', (
      select jsonb_build_object(
        'total_micro', coalesce(sum(a.balance) filter (where a.kind <> 'cwu_genesis'), 0)::text,
        'reserve_micro', coalesce(sum(a.balance) filter (where a.kind = 'cwu_reserve'), 0)::text,
        'in_pools_micro', coalesce(sum(a.balance) filter (where a.kind = 'pool'), 0)::text,
        'insurance_micro', coalesce(sum(a.balance) filter (where a.kind = 'insurance'), 0)::text
      )
        from public.accounts a
        join public.currencies c on c.id = a.currency_id
       where c.is_cwu
    ),
    'members', coalesce((
      select jsonb_agg(jsonb_build_object(
               'code', n.code, 'name', n.name, 'membership', n.membership, 'tier', n.tier,
               'joined_at', n.joined_at, 'suspension_reason', n.suspension_reason,
               'currency_code', c.code,
               'incidents', (select count(*) from public.incidents i where i.nation_id = n.id),
               'serious_incidents', (select count(*) from public.incidents i
                                      where i.nation_id = n.id and i.severity = 'serious')
             ) order by n.joined_at, n.name)
        from public.nations n
        left join public.currencies c on c.nation_id = n.id
       where not n.is_sandbox
    ), '[]'::jsonb),
    'markets', coalesce((
      select jsonb_agg(jsonb_build_object(
               'code', c.code, 'name', c.name, 'symbol', c.symbol, 'decimals', c.decimals,
               'nation_code', n.code, 'nation_name', n.name, 'tier', n.tier, 'status', p.status,
               'fee_bps', p.fee_bps, 'currency_reserve', ca.balance::text, 'cwu_reserve', wa.balance::text,
               'starting_cwu', p.starting_cwu::text,
               'paid_in_cwu', greatest(wa.balance - p.starting_cwu, 0)::text, 'opened_at', p.opened_at
             ) order by c.code)
        from public.pools p
        join public.currencies c on c.id = p.currency_id
        join public.nations n on n.id = c.nation_id
        join public.accounts ca on ca.id = p.currency_account_id
        join public.accounts wa on wa.id = p.cwu_account_id
       where not n.is_sandbox
    ), '[]'::jsonb),
    'incidents', coalesce((
      select jsonb_agg(x order by x->>'created_at' desc)
        from (
          select jsonb_build_object(
                   'id', i.id, 'nation_code', n.code, 'nation_name', n.name, 'kind', i.kind,
                   'severity', i.severity, 'summary', i.summary, 'decision', i.decision,
                   'nation_response', i.nation_response, 'supersedes', i.supersedes,
                   'created_at', i.created_at
                 ) as x
            from public.incidents i
            join public.nations n on n.id = i.nation_id
           where not n.is_sandbox
           order by i.created_at desc
           limit 100
        ) recent
    ), '[]'::jsonb)
  )
$$;
