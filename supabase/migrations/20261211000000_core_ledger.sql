-- Jollex Commonwealth Exchange: core ledger.
--
-- Double-entry: every journal entry is a set of postings that sum to zero per currency.
-- Amounts are bigint minor units (a currency's `decimals`; CWU has 6).
-- Postings and journal entries are append-only. Corrections are new, reversing entries.
--
-- The Commonwealth Unit (CWU) supply is fixed at 1,000,000,000. The genesis entry below
-- moves it from a locked genesis account into the Commonwealth Reserve. The genesis
-- account can never be posted to again, and every later entry must balance, so the
-- total CWU in all other accounts is always exactly one billion.
--
-- RLS is on for every table with no policies: clients can't read or write anything yet.
-- All access will go through SECURITY DEFINER functions.


-- ---------------------------------------------------------------- nations & currencies

create table public.nations (
  id            uuid primary key default gen_random_uuid(),
  code          text not null unique check (code ~ '^[A-Z]{2}$'),
  name          text not null check (length(name) between 2 and 120),
  membership    text not null check (membership in ('hosted', 'connected')),
  tier          text not null default 'probation'
                  check (tier in ('probation', 'member', 'trusted', 'suspended')),
  suspended_at  timestamptz,
  suspension_reason text,
  joined_at     timestamptz not null default now(),
  check ((tier = 'suspended') = (suspended_at is not null))
);

create table public.currencies (
  id         uuid primary key default gen_random_uuid(),
  code       text not null unique check (code ~ '^[A-Z]{3,4}$'),
  name       text not null,
  symbol     text not null check (length(symbol) between 1 and 4),
  decimals   smallint not null check (decimals between 0 and 6),
  nation_id  uuid references public.nations(id),
  is_cwu     boolean not null default false,
  check (is_cwu = (nation_id is null)),
  check (not is_cwu or (code = 'CWU' and decimals = 6))
);
create unique index currencies_one_cwu on public.currencies ((true)) where is_cwu;
create unique index currencies_one_per_nation on public.currencies (nation_id) where nation_id is not null;

-- ---------------------------------------------------------------- accounts

-- Accounts are JEX's own books. For each member currency, JEX's single real account at
-- that member's bank is split into sub-accounts (pool, escrow, custody per nation, fees,
-- bond), mirrored by one contra account `member_bank` whose negated balance must equal
-- the member bank's statement.
create table public.accounts (
  id             uuid primary key default gen_random_uuid(),
  currency_id    uuid not null references public.currencies(id),
  kind           text not null check (kind in (
                   'cwu_genesis',   -- locked after genesis
                   'cwu_reserve',   -- unissued CWU
                   'pool',          -- a currency pool's holdings (member currency or CWU side)
                   'escrow',        -- deals on hold
                   'custody',       -- wallets held for citizens of `for_nation_id`
                   'fees',
                   'bond',          -- a nation's bond, held in another member's currency
                   'insurance',
                   'member_bank'    -- contra: JEX's real account at the member bank
                 )),
  for_nation_id  uuid references public.nations(id),
  label          text not null,
  allow_negative boolean not null default false,
  locked         boolean not null default false,
  balance        bigint not null default 0,
  created_at     timestamptz not null default now(),
  check (allow_negative or balance >= 0),
  check ((kind in ('custody', 'bond')) = (for_nation_id is not null))
);
create unique index accounts_singletons on public.accounts (kind, currency_id)
  where kind in ('cwu_genesis', 'cwu_reserve', 'escrow', 'fees', 'insurance', 'member_bank');
create unique index accounts_per_nation on public.accounts (kind, currency_id, for_nation_id)
  where for_nation_id is not null;

-- ---------------------------------------------------------------- journal

create table public.journal_entries (
  id          uuid primary key default gen_random_uuid(),
  kind        text not null check (kind in (
                'genesis', 'pool_open', 'swap', 'deal', 'transfer_in', 'transfer_out',
                'fee', 'bond', 'reversal', 'adjustment')),
  memo        text,
  idempotency_key text unique,
  reverses    uuid references public.journal_entries(id),
  created_at  timestamptz not null default now()
);

create table public.postings (
  id          bigint generated always as identity primary key,
  journal_id  uuid not null references public.journal_entries(id),
  account_id  uuid not null references public.accounts(id),
  amount      bigint not null check (amount <> 0)
);
create index postings_journal on public.postings (journal_id);
create index postings_account on public.postings (account_id, id);

-- Apply each posting to its account balance; refuse locked accounts and overdrafts.
create function public._apply_posting() returns trigger
language plpgsql as $$
declare
  a public.accounts%rowtype;
begin
  select * into a from public.accounts where id = new.account_id for update;
  if a.locked then
    raise exception 'account % is locked', a.label;
  end if;
  update public.accounts set balance = balance + new.amount where id = new.account_id;
  return new;
end $$;

create trigger postings_apply before insert on public.postings
  for each row execute function public._apply_posting();

-- At commit, every journal must balance to zero in each currency.
create function public._check_journal_balanced() returns trigger
language plpgsql as $$
begin
  if exists (
    select 1
      from public.postings p
      join public.accounts a on a.id = p.account_id
     where p.journal_id = new.journal_id
     group by a.currency_id
    having sum(p.amount) <> 0
  ) then
    raise exception 'journal % does not balance', new.journal_id;
  end if;
  return null;
end $$;

create constraint trigger postings_balanced after insert on public.postings
  deferrable initially deferred
  for each row execute function public._check_journal_balanced();

-- Append-only.
create function public._no_change() returns trigger
language plpgsql as $$
begin
  raise exception '% is append-only', tg_table_name;
end $$;

create trigger postings_append_only before update or delete on public.postings
  for each row execute function public._no_change();
create trigger journal_append_only before update or delete on public.journal_entries
  for each row execute function public._no_change();

-- Balance, lock and genesis guards on accounts: balances only change through postings.
create function public._guard_account_update() returns trigger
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
  if new.balance <> old.balance and pg_trigger_depth() < 2 then
    raise exception 'balances only change through postings';
  end if;
  return new;
end $$;

create trigger accounts_guard before update on public.accounts
  for each row execute function public._guard_account_update();
create trigger accounts_no_delete before delete on public.accounts
  for each row execute function public._no_change();

-- ---------------------------------------------------------------- pools

create table public.pools (
  id                  uuid primary key default gen_random_uuid(),
  currency_id         uuid not null unique references public.currencies(id),
  currency_account_id uuid not null unique references public.accounts(id),
  cwu_account_id      uuid not null unique references public.accounts(id),
  starting_cwu        bigint not null check (starting_cwu > 0),
  fee_bps             integer not null default 30 check (fee_bps between 0 and 9999),
  status              text not null default 'active' check (status in ('active', 'paused')),
  paused_reason       text,
  opened_at           timestamptz not null default now()
);

-- CWU sellers may withdraw: everything above the starting amount.
create function public.pool_withdrawable_cwu(p_pool uuid) returns bigint
language sql stable as $$
  select a.balance - p.starting_cwu
    from public.pools p join public.accounts a on a.id = p.cwu_account_id
   where p.id = p_pool
$$;

-- ---------------------------------------------------------------- incidents (report cards)

create table public.incidents (
  id          text primary key default ('INC-' || upper(substr(md5(gen_random_uuid()::text), 1, 8))),
  nation_id   uuid not null references public.nations(id),
  kind        text not null check (kind in (
                'balance_mismatch', 'seizure', 'unresponsive', 'price_brake',
                'outflow_cap', 'supply_report', 'wash_trading', 'complaint', 'other')),
  severity    text not null check (severity in ('info', 'warning', 'serious')),
  summary     text not null check (length(summary) between 5 and 1000),
  decision    text,
  nation_response text,
  -- An appeal or later decision is a new incident row that points back here.
  supersedes  text references public.incidents(id),
  created_at  timestamptz not null default now()
);
create trigger incidents_append_only before update or delete on public.incidents
  for each row execute function public._no_change();

-- ---------------------------------------------------------------- RLS: closed by default

alter table public.nations enable row level security;
alter table public.currencies enable row level security;
alter table public.accounts enable row level security;
alter table public.journal_entries enable row level security;
alter table public.postings enable row level security;
alter table public.pools enable row level security;
alter table public.incidents enable row level security;

-- ---------------------------------------------------------------- genesis: 1,000,000,000 CWU

do $$
declare
  v_cwu uuid;
  v_genesis uuid;
  v_reserve uuid;
  v_journal uuid;
  v_supply constant bigint := 1000000000::bigint * 1000000; -- one billion, 6 decimals
begin
  insert into public.currencies (code, name, symbol, decimals, is_cwu)
  values ('CWU', 'Commonwealth Unit', 'CWU', 6, true)
  returning id into v_cwu;

  insert into public.accounts (currency_id, kind, label, allow_negative)
  values (v_cwu, 'cwu_genesis', 'CWU genesis', true)
  returning id into v_genesis;

  insert into public.accounts (currency_id, kind, label)
  values (v_cwu, 'cwu_reserve', 'Commonwealth Reserve')
  returning id into v_reserve;

  insert into public.journal_entries (kind, memo, idempotency_key)
  values ('genesis', 'One billion Commonwealth Units, created once', 'cwu-genesis')
  returning id into v_journal;

  insert into public.postings (journal_id, account_id, amount) values
    (v_journal, v_genesis, -v_supply),
    (v_journal, v_reserve,  v_supply);

  update public.accounts set locked = true where id = v_genesis;
end $$;

-- No new CWU accounts of the genesis kind, ever.
create function public._no_second_genesis() returns trigger
language plpgsql as $$
begin
  if new.kind = 'cwu_genesis' then
    raise exception 'the CWU supply is fixed at one billion';
  end if;
  return new;
end $$;
create trigger accounts_no_second_genesis before insert on public.accounts
  for each row execute function public._no_second_genesis();

-- Total CWU outside the genesis account. Always 1,000,000,000.000000.
-- security_invoker: the caller's RLS applies (Supabase exposes public views over the API).
create view public.cwu_supply with (security_invoker = true) as
select sum(a.balance) as total_micro,
       sum(a.balance) / 1000000.0 as total_cwu
  from public.accounts a
  join public.currencies c on c.id = a.currency_id
 where c.is_cwu and a.kind <> 'cwu_genesis';
