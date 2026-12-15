-- Swaps for citizens: deposits in, a swap through two jars, payouts out.
--
-- Also changes three rules (decided 2026-12-15):
--   * Safety rule 1: sellers may take CWU buyers paid in PLUS 25% of a jar's starting CWU.
--     A jar's CWU never falls below 75% of its start (`_jex_cwu_floor`). Without the release a
--     new jar could never pay anyone, so no swap could ever happen. Same numbers as @jex/core.
--   * Every jar opens 1:1: N whole units of the currency against N CWU (opening and resizing).
--   * JEX's account at each bank must hold exactly what JEX's books say (jar + money waiting
--     to move + money set aside for JEX). A bank that reports LESS pauses the jar at once.
--
-- How a swap works (A → B):
--   1. jex_swap_create (server only): quote, lock the price for 30 minutes, hand out a
--      reference like JEX-7KQ2-91AD and the account to pay into.
--   2. The person pays exactly that amount into JEX's account at A's bank, reference in the note.
--   3. The deposit reaches JEX: hosted banks at once (trigger on bank.transfers); connected
--      banks by a push to POST /api/v1/deposits or when JEX polls GET {bank}/deposits.
--      Ledger: member_bank(A) → escrow(A).
--   4. JEX swaps: escrow(A) → jar A → CWU → jar B → escrow(B), then a payout to the person's
--      account at B's bank (hosted: at once; connected: POST {bank}/transfers, one-time id).
--      When the bank confirms: escrow(B) → member_bank(B).
--   5. Wrong amount, expired quote, price moved more than allowed, jar paused, unknown
--      reference: the deposit goes back to the account it came from (a refund payout).
-- Payments into JEX's account without a JEX reference (a country funding its jar) are not
-- deposits and are ignored here.

-- ================================================================ 1. safety rule 1: 25% release

create function public._jex_cwu_floor(p_starting bigint) returns bigint
language sql immutable set search_path = '' as $$
  select p_starting - p_starting * 2500 / 10000
$$;

create or replace function public.pool_withdrawable_cwu(p_pool uuid) returns bigint
language sql stable set search_path = '' as $$
  select greatest(a.balance - public._jex_cwu_floor(p.starting_cwu), 0)
    from public.pools p join public.accounts a on a.id = p.cwu_account_id
   where p.id = p_pool
$$;

-- Most paid-in CWU a jar may hold, by level (same as TIER_RULES in @jex/core).
create function public._jex_tier_limit(p_tier text) returns bigint
language sql immutable set search_path = '' as $$
  select (case p_tier when 'probation' then 10000 when 'member' then 100000 when 'trusted' then 1000000 else 0 end)::bigint * 1000000
$$;

-- ================================================================ 2. pool maths (mirror of @jex/core amm.ts)

-- Sell currency into a jar for CWU. Capped at the withdrawable CWU, like sellCurrency().
create function public._jex_amm_sell(x numeric, y numeric, p_start bigint, p_fee int, p_in numeric,
                                     out amount_in bigint, out amount_out bigint, out capped boolean)
language plpgsql immutable set search_path = '' as $$
declare
  eff numeric := div(p_in * (10000 - p_fee), 10000);
  v_full numeric;
  lim numeric;
  need numeric;
begin
  v_full := div(y * eff, x + eff);
  lim := greatest(y - public._jex_cwu_floor(p_start), 0);
  amount_in := p_in;
  amount_out := v_full;
  capped := false;
  if v_full > lim then
    capped := true;
    amount_out := lim;
    if lim = 0 then
      amount_in := 0;
    else
      need := div(lim * x + (y - lim) - 1, y - lim);
      amount_in := least(div(need * 10000 + (10000 - p_fee) - 1, 10000 - p_fee), p_in);
    end if;
  end if;
end $$;

-- Buy currency from a jar with CWU, like buyCurrency().
create function public._jex_amm_buy(x numeric, y numeric, p_fee int, p_in numeric) returns bigint
language sql immutable set search_path = '' as $$
  select div(x * div(p_in * (10000 - p_fee), 10000), y + div(p_in * (10000 - p_fee), 10000))::bigint
$$;

-- A → CWU → B at today's jar sizes. {amount_in, cwu, amount_out} or {error}.
create function public._jex_swap_quote(p_from uuid, p_to uuid, p_amount bigint) returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare
  pa public.pools;
  pb public.pools;
  ca public.currencies;
  cb public.currencies;
  na public.nations;
  nb public.nations;
  xa bigint; ya bigint; xb bigint; yb bigint;
  s record;
  v_out bigint;
begin
  if p_from = p_to then return jsonb_build_object('error', 'choose two different currencies'); end if;
  select * into ca from public.currencies where id = p_from;
  select * into cb from public.currencies where id = p_to;
  select * into pa from public.pools where currency_id = p_from;
  select * into pb from public.pools where currency_id = p_to;
  if pa.id is null then return jsonb_build_object('error', format('%s has no jar', ca.code)); end if;
  if pb.id is null then return jsonb_build_object('error', format('%s has no jar', cb.code)); end if;
  select * into na from public.nations where id = ca.nation_id;
  select * into nb from public.nations where id = cb.nation_id;
  if pa.status <> 'active' then return jsonb_build_object('error', format('the %s jar is paused', ca.code)); end if;
  if pb.status <> 'active' then return jsonb_build_object('error', format('the %s jar is paused', cb.code)); end if;
  if na.tier = 'suspended' then return jsonb_build_object('error', format('%s is suspended', na.name)); end if;
  if nb.tier = 'suspended' then return jsonb_build_object('error', format('%s is suspended', nb.name)); end if;
  if p_amount is null or p_amount <= 0 then return jsonb_build_object('error', 'the amount must be more than 0'); end if;
  select balance into xa from public.accounts where id = pa.currency_account_id;
  select balance into ya from public.accounts where id = pa.cwu_account_id;
  select balance into xb from public.accounts where id = pb.currency_account_id;
  select balance into yb from public.accounts where id = pb.cwu_account_id;
  s := public._jex_amm_sell(xa, ya, pa.starting_cwu, pa.fee_bps, p_amount);
  if s.amount_out <= 0 then
    return jsonb_build_object('error', format('no CWU can leave the %s jar right now', ca.code));
  end if;
  if s.capped then
    return jsonb_build_object('error', format('the %s jar can''t take that much right now: at most %s %s',
      ca.code, rtrim(rtrim(to_char(s.amount_in::numeric / power(10, ca.decimals), 'FM999,999,999,999,990.999999'), '0'), '.'), ca.code));
  end if;
  v_out := public._jex_amm_buy(xb, yb, pb.fee_bps, s.amount_out);
  if v_out <= 0 then return jsonb_build_object('error', 'that amount is too small'); end if;
  if greatest(yb + s.amount_out - pb.starting_cwu, 0) > public._jex_tier_limit(nb.tier) then
    return jsonb_build_object('error', format('%s has reached its trading limit, so buying %s is paused', nb.name, cb.code));
  end if;
  return jsonb_build_object('amount_in', p_amount, 'cwu', s.amount_out, 'amount_out', v_out);
end $$;

-- ================================================================ 3. tables

create table public.swaps (
  id             uuid primary key default gen_random_uuid(),
  reference      text not null unique check (reference ~ '^JEX-[A-Z0-9]{4}-[A-Z0-9]{4}$'),
  user_id        uuid not null,
  from_currency  uuid not null references public.currencies(id),
  to_currency    uuid not null references public.currencies(id),
  amount_in      bigint not null check (amount_in > 0),
  quoted_out     bigint not null check (quoted_out > 0),
  min_out        bigint not null check (min_out > 0),
  payout_account text not null check (char_length(payout_account) between 3 and 60),
  status         text not null default 'awaiting_deposit' check (status in (
                   'awaiting_deposit', 'paying', 'paid', 'refunding', 'refunded', 'expired', 'failed')),
  status_note    text,
  cwu            bigint,
  amount_out     bigint,
  journal_id     uuid references public.journal_entries(id),
  expires_at     timestamptz not null,
  created_at     timestamptz not null default now(),
  updated_at     timestamptz not null default now(),
  check (from_currency <> to_currency)
);
create index swaps_user on public.swaps (user_id, created_at desc);
create index swaps_open on public.swaps (status) where status in ('awaiting_deposit', 'paying', 'refunding', 'failed');

create table public.deposits (
  id           uuid primary key default gen_random_uuid(),
  currency_id  uuid not null references public.currencies(id),
  bank_tx_id   text not null check (char_length(bank_tx_id) between 1 and 120),
  amount       bigint not null check (amount > 0),
  from_account text,
  reference    text,
  received_at  timestamptz not null,
  source       text not null check (source in ('push', 'poll', 'hosted')),
  swap_id      uuid references public.swaps(id),
  status       text not null check (status in ('received', 'swapped', 'refunding', 'refunded', 'held')),
  note         text,
  journal_id   uuid not null references public.journal_entries(id),
  recorded_at  timestamptz not null default now(),
  unique (currency_id, bank_tx_id)
);
create index deposits_recent on public.deposits (recorded_at desc);

create table public.payouts (
  id          uuid primary key default gen_random_uuid(),
  currency_id uuid not null references public.currencies(id),
  to_account  text not null check (char_length(to_account) between 3 and 60),
  amount      bigint not null check (amount > 0),
  purpose     text not null check (purpose in ('swap', 'refund')),
  swap_id     uuid references public.swaps(id),
  deposit_id  uuid references public.deposits(id),
  status      text not null default 'pending' check (status in ('pending', 'sent', 'failed')),
  attempts    int not null default 0,
  last_error  text,
  bank_tx_id  text,
  journal_id  uuid references public.journal_entries(id),
  created_at  timestamptz not null default now(),
  sent_at     timestamptz
);
create index payouts_pending on public.payouts (currency_id, created_at) where status = 'pending';

alter table public.swaps enable row level security;
alter table public.deposits enable row level security;
alter table public.payouts enable row level security;

alter table public.bank_links add column deposits_cursor timestamptz;
alter table public.bank_links add column last_poll_at timestamptz;

-- ================================================================ 4. ledger helpers

create function public._jex_account(p_currency uuid, p_kind text) returns uuid
language plpgsql security definer set search_path = '' as $$
declare
  v uuid;
  c public.currencies;
begin
  select id into v from public.accounts where currency_id = p_currency and kind = p_kind;
  if v is not null then return v; end if;
  select * into c from public.currencies where id = p_currency;
  insert into public.accounts (currency_id, kind, label, allow_negative)
  values (c.id, p_kind,
          case p_kind
            when 'member_bank' then 'JEX''s account at ' || (select name from public.nations where id = c.nation_id) || '''s central bank'
            when 'escrow' then c.code || ' waiting to move (deposits and payouts)'
            when 'fees' then c.code || ' set aside for JEX (taken out of a jar)'
          end,
          p_kind = 'member_bank')
  on conflict do nothing
  returning id into v;
  if v is null then
    select id into v from public.accounts where currency_id = p_currency and kind = p_kind;
  end if;
  return v;
end $$;

-- A deposit's money has gone back or the swap has paid: settle the payout in the books.
create function public._jex_payout_done(p_payout uuid, p_bank_tx text) returns void
language plpgsql security definer set search_path = '' as $$
declare
  po public.payouts;
  v_journal uuid;
begin
  select * into po from public.payouts where id = p_payout for update;
  if po.status = 'sent' then return; end if;
  insert into public.journal_entries (kind, memo, idempotency_key)
  values ('transfer_out',
          case po.purpose when 'swap' then 'Swap payout to ' else 'Refund to ' end || po.to_account,
          'payout:' || po.id)
  returning id into v_journal;
  insert into public.postings (journal_id, account_id, amount) values
    (v_journal, public._jex_account(po.currency_id, 'escrow'), -po.amount),
    (v_journal, public._jex_account(po.currency_id, 'member_bank'), po.amount);
  update public.payouts set status = 'sent', sent_at = now(), bank_tx_id = left(p_bank_tx, 120),
         journal_id = v_journal, attempts = attempts + 1, last_error = null
   where id = po.id;
  if po.purpose = 'swap' then
    update public.swaps set status = 'paid', status_note = null, updated_at = now() where id = po.swap_id;
  else
    update public.deposits set status = 'refunded' where id = po.deposit_id;
    update public.swaps set status = 'refunded', updated_at = now() where id = po.swap_id and status = 'refunding';
  end if;
end $$;

create function public._jex_payout_failed(p_payout uuid, p_error text, p_final boolean) returns void
language plpgsql security definer set search_path = '' as $$
declare po public.payouts;
begin
  select * into po from public.payouts where id = p_payout for update;
  if po.status <> 'pending' then return; end if;
  update public.payouts set attempts = attempts + 1, last_error = left(p_error, 300),
         status = case when p_final then 'failed' else 'pending' end
   where id = po.id;
  if p_final and po.swap_id is not null then
    update public.swaps set status = 'failed', updated_at = now(),
           status_note = 'The bank refused the ' || case po.purpose when 'swap' then 'payout' else 'refund' end
                         || ': ' || left(p_error, 200) || '. The JEX team will sort it out.'
     where id = po.swap_id;
  end if;
end $$;

-- Hosted banks live in this database: pay straight away. Connected banks wait for the server.
create function public._jex_try_hosted_payout(p_payout uuid) returns void
language plpgsql security definer set search_path = '' as $$
declare
  po public.payouts;
  c public.currencies;
  n public.nations;
  j bank.accounts;
  t bank.accounts;
  tr bank.transfers;
  v_ref text;
begin
  select * into po from public.payouts where id = p_payout;
  select * into c from public.currencies where id = po.currency_id;
  select * into n from public.nations where id = c.nation_id;
  if n.membership <> 'hosted' or po.status <> 'pending' then return; end if;
  select * into j from bank.accounts where nation_id = n.id and kind = 'jex';
  select * into t from bank.accounts
   where nation_id = n.id and number = upper(regexp_replace(po.to_account, '\s', '', 'g'))
     and kind in ('checking', 'savings', 'treasury');
  if j.id is null then perform public._jex_payout_failed(po.id, 'the bank has no JEX account', true); return; end if;
  if t.id is null then perform public._jex_payout_failed(po.id, 'no account ' || po.to_account || ' at this bank', true); return; end if;
  select reference into v_ref from public.swaps where id = po.swap_id;
  begin
    insert into bank.transfers (nation_id, from_account, to_account, amount, kind, note)
    values (n.id, j.id, t.id, po.amount, 'payment',
            case po.purpose when 'swap' then 'JEX swap ' else 'JEX refund ' end || coalesce(v_ref, ''))
    returning * into tr;
  exception when others then
    perform public._jex_payout_failed(po.id, sqlerrm, true);
    return;
  end;
  perform public._jex_payout_done(po.id, tr.ref);
end $$;

-- Send a deposit back where it came from.
create function public._jex_refund(p_deposit uuid, p_note text) returns void
language plpgsql security definer set search_path = '' as $$
declare
  d public.deposits;
  v_payout uuid;
begin
  select * into d from public.deposits where id = p_deposit for update;
  if d.from_account is null then
    update public.deposits set status = 'held', note = p_note || ' JEX doesn''t know which account it came from, so the JEX team will return it.'
     where id = d.id;
    update public.swaps set status = 'refunding', status_note = p_note, updated_at = now()
     where id = d.swap_id and status = 'awaiting_deposit';
    return;
  end if;
  update public.deposits set status = 'refunding', note = p_note where id = d.id;
  update public.swaps set status = 'refunding', status_note = p_note, updated_at = now()
   where id = d.swap_id and status = 'awaiting_deposit';
  insert into public.payouts (currency_id, to_account, amount, purpose, swap_id, deposit_id)
  values (d.currency_id, d.from_account, d.amount, 'refund', d.swap_id, d.id)
  returning id into v_payout;
  perform public._jex_try_hosted_payout(v_payout);
end $$;

-- Match a deposit to its swap and carry the swap out, or refund it.
create function public._jex_process_deposit(p_deposit uuid) returns void
language plpgsql security definer set search_path = '' as $$
declare
  d public.deposits;
  s public.swaps;
  ca public.currencies;
  cb public.currencies;
  pa public.pools;
  pb public.pools;
  q jsonb;
  v_ref text;
  v_journal uuid;
  v_payout uuid;
  v_in bigint;
  v_cwu bigint;
  v_out bigint;
begin
  select * into d from public.deposits where id = p_deposit for update;
  if d.status <> 'received' then return; end if;
  v_ref := upper(substring(coalesce(d.reference, '') from '(?i)JEX-[A-Z0-9]{4}-[A-Z0-9]{4}'));
  select * into s from public.swaps where reference = v_ref for update;
  if s.id is null or s.from_currency <> d.currency_id or s.status <> 'awaiting_deposit' then
    perform public._jex_refund(d.id, case when s.id is null then 'No swap has the reference ' || coalesce(v_ref, '(none)') || '.'
                                          when s.from_currency <> d.currency_id then 'Swap ' || v_ref || ' is paid in a different currency.'
                                          else 'Swap ' || v_ref || ' already has its deposit.' end);
    return;
  end if;
  update public.deposits set swap_id = s.id where id = d.id;
  select * into ca from public.currencies where id = s.from_currency;
  select * into cb from public.currencies where id = s.to_currency;
  if d.received_at > s.expires_at then
    perform public._jex_refund(d.id, 'The money arrived after the quote ran out.');
    return;
  end if;
  if d.amount <> s.amount_in then
    perform public._jex_refund(d.id, format('%s %s arrived, but the swap needed exactly %s %s.',
      rtrim(rtrim(to_char(d.amount::numeric / power(10, ca.decimals), 'FM999,999,999,999,990.999999'), '0'), '.'), ca.code,
      rtrim(rtrim(to_char(s.amount_in::numeric / power(10, ca.decimals), 'FM999,999,999,999,990.999999'), '0'), '.'), ca.code));
    return;
  end if;
  -- Lock both jars (fixed order) and their accounts, then price the swap at today's sizes.
  perform 1 from public.pools where currency_id in (s.from_currency, s.to_currency) order by id for update;
  select * into pa from public.pools where currency_id = s.from_currency;
  select * into pb from public.pools where currency_id = s.to_currency;
  perform 1 from public.accounts
   where id in (pa.currency_account_id, pa.cwu_account_id, pb.currency_account_id, pb.cwu_account_id)
   order by id for update;
  q := public._jex_swap_quote(s.from_currency, s.to_currency, d.amount);
  if q ? 'error' then
    perform public._jex_refund(d.id, 'The swap couldn''t go ahead: ' || (q ->> 'error') || '.');
    return;
  end if;
  v_in := (q ->> 'amount_in')::bigint;
  v_cwu := (q ->> 'cwu')::bigint;
  v_out := (q ->> 'amount_out')::bigint;
  if v_out < s.min_out then
    perform public._jex_refund(d.id, 'The price moved more than the swap allowed.');
    return;
  end if;
  insert into public.journal_entries (kind, memo, idempotency_key)
  values ('swap', 'Swap ' || s.reference || ': ' || ca.code || ' to ' || cb.code, 'swap:' || s.id)
  returning id into v_journal;
  insert into public.postings (journal_id, account_id, amount) values
    (v_journal, public._jex_account(ca.id, 'escrow'), -v_in),
    (v_journal, pa.currency_account_id, v_in),
    (v_journal, pa.cwu_account_id, -v_cwu),
    (v_journal, pb.cwu_account_id, v_cwu),
    (v_journal, pb.currency_account_id, -v_out),
    (v_journal, public._jex_account(cb.id, 'escrow'), v_out);
  update public.swaps set status = 'paying', status_note = null, cwu = v_cwu, amount_out = v_out,
         journal_id = v_journal, updated_at = now()
   where id = s.id;
  update public.deposits set status = 'swapped' where id = d.id;
  insert into public.payouts (currency_id, to_account, amount, purpose, swap_id, deposit_id)
  values (cb.id, s.payout_account, v_out, 'swap', s.id, d.id)
  returning id into v_payout;
  perform public._jex_try_hosted_payout(v_payout);
end $$;

-- Book money that arrived in JEX's account at a bank (member_bank → escrow) and process it.
-- Returns {id, duplicate}. The same bank transaction is only ever booked once.
create function public._jex_record_deposit(p_currency uuid, p_tx text, p_amount bigint, p_from text,
                                           p_reference text, p_received timestamptz, p_source text) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  c public.currencies;
  v_journal uuid;
  v_id uuid;
begin
  select * into c from public.currencies where id = p_currency and not is_cwu;
  if c.id is null then raise exception 'unknown currency'; end if;
  if p_tx is null or char_length(btrim(p_tx)) not between 1 and 120 then raise exception 'the deposit needs the bank''s transaction id'; end if;
  if p_amount is null or p_amount <= 0 then raise exception 'the deposit amount must be more than 0'; end if;
  select id into v_id from public.deposits where currency_id = c.id and bank_tx_id = btrim(p_tx);
  if v_id is not null then return jsonb_build_object('id', v_id, 'duplicate', true); end if;
  insert into public.journal_entries (kind, memo, idempotency_key)
  values ('transfer_in', 'Deposit ' || left(coalesce(substring(p_reference from '(?i)JEX-[A-Z0-9]{4}-[A-Z0-9]{4}'), ''), 20)
                         || ' from ' || coalesce(left(p_from, 60), 'unknown account'),
          'deposit:' || c.id || ':' || btrim(p_tx))
  on conflict (idempotency_key) do nothing
  returning id into v_journal;
  if v_journal is null then
    select id into v_id from public.deposits where currency_id = c.id and bank_tx_id = btrim(p_tx);
    return jsonb_build_object('id', v_id, 'duplicate', true);
  end if;
  insert into public.postings (journal_id, account_id, amount) values
    (v_journal, public._jex_account(c.id, 'member_bank'), -p_amount),
    (v_journal, public._jex_account(c.id, 'escrow'), p_amount);
  insert into public.deposits (currency_id, bank_tx_id, amount, from_account, reference, received_at, source, status, journal_id)
  values (c.id, btrim(p_tx), p_amount, nullif(left(btrim(coalesce(p_from, '')), 60), ''), left(p_reference, 200),
          least(coalesce(p_received, now()), now()), p_source, 'received', v_journal)
  returning id into v_id;
  perform public._jex_process_deposit(v_id);
  return jsonb_build_object('id', v_id, 'duplicate', false);
end $$;

-- Hosted banks: a payment into the bank's JEX account with a JEX reference is a deposit.
create function public._jex_hosted_deposit() returns trigger
language plpgsql security definer set search_path = '' as $$
declare
  c public.currencies;
  v_from text;
begin
  if new.kind <> 'payment' or coalesce(new.note, '') !~* 'JEX-[A-Z0-9]{4}-[A-Z0-9]{4}' then return null; end if;
  if not exists (select 1 from bank.accounts where id = new.to_account and kind = 'jex') then return null; end if;
  select * into c from public.currencies where nation_id = new.nation_id;
  select number into v_from from bank.accounts where id = new.from_account;
  perform public._jex_record_deposit(c.id, new.ref, new.amount, v_from, new.note, new.created_at, 'hosted');
  return null;
end $$;
create trigger transfers_jex_deposit after insert on bank.transfers
  for each row execute function public._jex_hosted_deposit();

-- Customers of a hosted bank may pay into the bank's JEX account (that is how they start a swap).
create or replace function public.bank_send(p_nation text, p_from uuid, p_to_number text, p_amount numeric, p_note text default null)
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
     and kind in ('checking', 'savings', 'treasury', 'jex');
  if t.id is null then raise exception 'no account with that number at this bank'; end if;
  insert into bank.transfers (nation_id, from_account, to_account, amount, kind, note, created_by)
  values (n.id, f.id, t.id, bank._to_minor(p_amount, cur.decimals), 'payment',
          nullif(left(btrim(coalesce(p_note, '')), 200), ''), auth.uid())
  returning * into tr;
  return jsonb_build_object('ref', tr.ref, 'amount', tr.amount::text,
                            'to_name', case when t.kind = 'jex' then 'Jollex Commonwealth Exchange' else bank._party_name(t.id) end);
end $$;

-- ================================================================ 5. swaps for people

-- Where to pay for a swap out of this currency: {bank_name, account_number, membership}.
create function public._jex_deposit_account(p_currency uuid) returns jsonb
language sql stable security definer set search_path = '' as $$
  select case when n.membership = 'hosted' then
           jsonb_build_object('membership', 'hosted', 'bank_name', coalesce(b.theme ->> 'displayName', n.name || ' central bank'),
                              'account_number', (select number from bank.accounts where nation_id = n.id and kind = 'jex'),
                              'bank_url', '/bank/' || lower(n.code))
         else jsonb_build_object('membership', 'connected', 'bank_name', coalesce(l.bank_name, n.name || ' central bank'),
                                 'account_number', l.jex_account_number) end
    from public.currencies c
    join public.nations n on n.id = c.nation_id
    left join public.bank_links l on l.nation_id = n.id
    left join public.nation_branding b on b.nation_id = n.id
   where c.id = p_currency
$$;

-- Server only (session + JEX_SERVER_SECRET): the server checks the payout account with the
-- receiving bank before calling this. p_amount is whole units, e.g. '100.50'.
create function public.jex_swap_create(p_secret text, p_from text, p_to text, p_amount text,
                                       p_payout_account text, p_slippage_bps int default 100) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  ca public.currencies;
  cb public.currencies;
  na public.nations;
  nb public.nations;
  v_amt bigint;
  v_num numeric;
  q jsonb;
  v_ref text;
  v_acct text := upper(regexp_replace(coalesce(p_payout_account, ''), '\s', '', 'g'));
  v_alpha text := 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  s public.swaps;
  dep jsonb;
begin
  if not public._jex_server_ok(p_secret) then raise exception 'not allowed'; end if;
  if auth.uid() is null then raise exception 'sign in first'; end if;
  select * into ca from public.currencies where code = upper(btrim(coalesce(p_from, ''))) and not is_cwu;
  select * into cb from public.currencies where code = upper(btrim(coalesce(p_to, ''))) and not is_cwu;
  if ca.id is null or cb.id is null then raise exception 'unknown currency'; end if;
  select * into na from public.nations where id = ca.nation_id;
  select * into nb from public.nations where id = cb.nation_id;
  if (na.is_sandbox or nb.is_sandbox) and not public._jex_is_admin() then raise exception 'unknown currency'; end if;
  if btrim(coalesce(p_amount, '')) !~ '^[0-9]{1,15}([.][0-9]{1,6})?$' then raise exception 'enter an amount like 100 or 12.50'; end if;
  v_num := btrim(p_amount)::numeric;
  if v_num * power(10, ca.decimals) <> trunc(v_num * power(10, ca.decimals)) then
    raise exception '% has % decimal places', ca.code, ca.decimals;
  end if;
  v_amt := (v_num * power(10, ca.decimals))::bigint;
  if v_acct !~ '^[A-Z0-9-]{3,60}$' then raise exception 'enter the account number to pay the % into', cb.code; end if;
  if p_slippage_bps is null or p_slippage_bps not between 0 and 500 then raise exception 'the price allowance must be 0%% to 5%%'; end if;
  if nb.membership = 'hosted' and not exists (
       select 1 from bank.accounts where nation_id = nb.id and number = v_acct and kind in ('checking', 'savings') and status = 'open') then
    raise exception 'there''s no open account % at % central bank', v_acct, nb.name;
  end if;
  if (select count(*) from public.swaps where user_id = auth.uid() and status = 'awaiting_deposit' and expires_at > now()) >= 3 then
    raise exception 'you already have 3 swaps waiting for money; pay or let one run out first';
  end if;
  if (select count(*) from public.swaps where user_id = auth.uid() and created_at > now() - interval '1 day') >= 30 then
    raise exception 'too many swaps today: at most 30';
  end if;
  dep := public._jex_deposit_account(ca.id);
  if dep ->> 'account_number' is null then raise exception '% can''t take deposits yet', ca.code; end if;
  q := public._jex_swap_quote(ca.id, cb.id, v_amt);
  if q ? 'error' then raise exception '%', q ->> 'error'; end if;
  loop
    v_ref := 'JEX-';
    for i in 1..8 loop
      v_ref := v_ref || substr(v_alpha, 1 + floor(random() * length(v_alpha))::int, 1);
      if i = 4 then v_ref := v_ref || '-'; end if;
    end loop;
    exit when not exists (select 1 from public.swaps where reference = v_ref);
  end loop;
  insert into public.swaps (reference, user_id, from_currency, to_currency, amount_in, quoted_out, min_out,
                            payout_account, expires_at)
  values (v_ref, auth.uid(), ca.id, cb.id, v_amt, (q ->> 'amount_out')::bigint,
          greatest(floor((q ->> 'amount_out')::numeric * (10000 - p_slippage_bps) / 10000)::bigint, 1),
          v_acct, now() + interval '30 minutes')
  returning * into s;
  return jsonb_build_object('reference', s.reference);
end $$;

create function public._jex_swap_json(s public.swaps) returns jsonb
language sql stable security definer set search_path = '' as $$
  select jsonb_build_object(
    'reference', s.reference, 'status', s.status, 'status_note', s.status_note,
    'from', jsonb_build_object('code', ca.code, 'name', ca.name, 'decimals', ca.decimals, 'nation', na.name, 'nation_code', na.code),
    'to', jsonb_build_object('code', cb.code, 'name', cb.name, 'decimals', cb.decimals, 'nation', nb.name, 'nation_code', nb.code),
    'amount_in', s.amount_in::text, 'quoted_out', s.quoted_out::text, 'min_out', s.min_out::text,
    'amount_out', s.amount_out::text, 'cwu', s.cwu::text,
    'payout_account', s.payout_account, 'expires_at', s.expires_at, 'created_at', s.created_at, 'updated_at', s.updated_at,
    'deposit', public._jex_deposit_account(ca.id),
    'deposits', coalesce((select jsonb_agg(jsonb_build_object('amount', d.amount::text, 'from_account', d.from_account,
                                    'status', d.status, 'note', d.note, 'received_at', d.received_at) order by d.recorded_at)
                          from public.deposits d where d.swap_id = s.id), '[]'::jsonb),
    'payouts', coalesce((select jsonb_agg(jsonb_build_object('purpose', p.purpose, 'amount', p.amount::text,
                                    'currency', (select code from public.currencies where id = p.currency_id),
                                    'to_account', p.to_account, 'status', p.status, 'sent_at', p.sent_at) order by p.created_at)
                         from public.payouts p where p.swap_id = s.id), '[]'::jsonb))
    from public.currencies ca, public.currencies cb, public.nations na, public.nations nb
   where ca.id = s.from_currency and cb.id = s.to_currency and na.id = ca.nation_id and nb.id = cb.nation_id
$$;

-- One swap, for the person who made it (or a JEX admin). Marks it expired once its time is up.
create function public.jex_swap_get(p_reference text) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare s public.swaps;
begin
  update public.swaps set status = 'expired', updated_at = now()
   where reference = upper(btrim(coalesce(p_reference, ''))) and status = 'awaiting_deposit' and expires_at < now() - interval '5 minutes';
  select * into s from public.swaps where reference = upper(btrim(coalesce(p_reference, '')));
  if s.id is null or (s.user_id is distinct from auth.uid() and not public._jex_is_admin()) then
    raise exception 'no swap with that reference';
  end if;
  return public._jex_swap_json(s);
end $$;

create function public.jex_my_swaps() returns jsonb
language plpgsql security definer set search_path = '' as $$
begin
  if auth.uid() is null then raise exception 'sign in first'; end if;
  update public.swaps set status = 'expired', updated_at = now()
   where user_id = auth.uid() and status = 'awaiting_deposit' and expires_at < now() - interval '5 minutes';
  return coalesce((select jsonb_agg(public._jex_swap_json(s) order by s.created_at desc)
                     from public.swaps s
                    where s.id in (select id from public.swaps where user_id = auth.uid() order by created_at desc limit 50)), '[]'::jsonb);
end $$;

-- ================================================================ 6. connected banks: deposits and payouts

-- Server only: banks to ask for new deposits. p_code limits it to one country; a bank is asked
-- at most every 10 seconds unless p_force.
create function public.jex_server_banks_to_poll(p_secret text, p_code text default null, p_force boolean default false) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare v jsonb;
begin
  if not public._jex_server_ok(p_secret) then raise exception 'not allowed'; end if;
  with due as (
    update public.bank_links l set last_poll_at = now()
      from public.nations n, public.currencies c
     where n.id = l.nation_id and c.nation_id = n.id and n.membership = 'connected'
       and l.protocol = 'jex-bank/2' and l.status = 'verified'
       and (p_code is null or n.code = upper(btrim(p_code)))
       and (p_force or l.last_poll_at is null or l.last_poll_at < now() - interval '10 seconds')
       and exists (select 1 from public.pools p where p.currency_id = c.id)
    returning n.code, l.base_url, l.access_key, c.code as currency, c.decimals,
              -- First time: from when the jar opened. No swap deposit can be older than that, and
              -- older payments (even ones that look like JEX references) must never be touched.
              coalesce(l.deposits_cursor, (select p.opened_at from public.pools p where p.currency_id = c.id)) as since)
  select coalesce(jsonb_agg(to_jsonb(due)), '[]'::jsonb) into v from due;
  return v;
end $$;

-- Server only: deposits a bank listed. p_items = [{id, amount:"12.50", from_account, reference, received_at}].
-- Payments without a JEX reference are skipped (a country funding its jar, for example).
create function public.jex_server_record_deposits(p_secret text, p_code text, p_items jsonb) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  n public.nations;
  c public.currencies;
  it jsonb;
  v_amt numeric;
  v_at timestamptz;
  v_max timestamptz;
  v_new int := 0;
  r jsonb;
begin
  if not public._jex_server_ok(p_secret) then raise exception 'not allowed'; end if;
  select * into n from public.nations where code = upper(btrim(coalesce(p_code, '')));
  select * into c from public.currencies where nation_id = n.id;
  if c.id is null then raise exception 'unknown country'; end if;
  for it in select * from jsonb_array_elements(coalesce(p_items, '[]'::jsonb)) loop
    begin
      v_at := (it ->> 'received_at')::timestamptz;
    exception when others then v_at := null;
    end;
    if v_at is not null and (v_max is null or v_at > v_max) then v_max := v_at; end if;
    continue when coalesce(it ->> 'reference', '') !~* 'JEX-[A-Z0-9]{4}-[A-Z0-9]{4}';
    continue when coalesce(it ->> 'amount', '') !~ '^[0-9]{1,15}([.][0-9]{1,8})?$';
    v_amt := (it ->> 'amount')::numeric * power(10, c.decimals);
    continue when v_amt <> trunc(v_amt) or v_amt <= 0;
    r := public._jex_record_deposit(c.id, it ->> 'id', v_amt::bigint, it ->> 'from_account', it ->> 'reference', v_at, 'poll');
    if not (r ->> 'duplicate')::boolean then v_new := v_new + 1; end if;
  end loop;
  -- Ask again from an hour before the newest payment seen, so late-listed payments aren't missed.
  if v_max is not null then
    update public.bank_links set deposits_cursor = greatest(coalesce(deposits_cursor, '-infinity'), v_max - interval '1 hour')
     where nation_id = n.id;
  end if;
  return jsonb_build_object('new', v_new);
end $$;

-- A central bank pushes a deposit (POST /api/v1/deposits, with its JEX API key).
create function public.jex_api_deposit(p_key text, p_id text, p_amount text, p_from text, p_reference text,
                                       p_received_at timestamptz default null) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  n public.nations := public._jex_api_nation(p_key);
  c public.currencies;
  v_num numeric;
  r jsonb;
  d public.deposits;
begin
  select * into c from public.currencies where nation_id = n.id;
  if c.id is null then raise exception 'your country has no currency on JEX yet'; end if;
  if coalesce(p_amount, '') !~ '^[0-9]{1,15}([.][0-9]{1,6})?$' then raise exception 'amount must be a number like 100.50'; end if;
  v_num := p_amount::numeric * power(10, c.decimals);
  if v_num <> trunc(v_num) then raise exception '% has % decimal places', c.code, c.decimals; end if;
  if coalesce(p_reference, '') !~* 'JEX-[A-Z0-9]{4}-[A-Z0-9]{4}' then
    return jsonb_build_object('ignored', true, 'reason', 'no JEX reference in the payment note');
  end if;
  r := public._jex_record_deposit(c.id, p_id, v_num::bigint, p_from, p_reference, p_received_at, 'push');
  select * into d from public.deposits where id = (r ->> 'id')::uuid;
  return jsonb_build_object('ignored', false, 'duplicate', (r ->> 'duplicate')::boolean, 'status', d.status, 'note', d.note);
end $$;

-- Server only: payouts waiting for connected banks, with what's needed to send them.
create function public.jex_server_pending_payouts(p_secret text, p_currency text default null) returns jsonb
language plpgsql stable security definer set search_path = '' as $$
begin
  if not public._jex_server_ok(p_secret) then raise exception 'not allowed'; end if;
  return coalesce((
    select jsonb_agg(jsonb_build_object(
             'id', po.id, 'to_account', po.to_account, 'amount_minor', po.amount::text, 'decimals', c.decimals,
             'currency', c.code, 'purpose', po.purpose, 'reference', s.reference, 'attempts', po.attempts,
             'base_url', l.base_url, 'access_key', l.access_key) order by po.created_at)
      from (select * from public.payouts where status = 'pending' and attempts < 50 order by created_at limit 25) po
      join public.currencies c on c.id = po.currency_id
      join public.nations n on n.id = c.nation_id and n.membership = 'connected'
      join public.bank_links l on l.nation_id = n.id and l.protocol = 'jex-bank/2'
      left join public.swaps s on s.id = po.swap_id
     where p_currency is null or c.code = upper(btrim(p_currency))), '[]'::jsonb);
end $$;

-- Server only: what the bank said about a payout.
create function public.jex_server_payout_result(p_secret text, p_id uuid, p_ok boolean, p_bank_tx text,
                                                p_error text, p_final boolean) returns jsonb
language plpgsql security definer set search_path = '' as $$
begin
  if not public._jex_server_ok(p_secret) then raise exception 'not allowed'; end if;
  if p_ok then
    perform public._jex_payout_done(p_id, coalesce(p_bank_tx, 'unknown'));
  else
    perform public._jex_payout_failed(p_id, coalesce(p_error, 'the bank refused it'), coalesce(p_final, false));
  end if;
  return jsonb_build_object('ok', true);
end $$;

-- Server only: the bank behind a currency, to check a payout account before a swap is made.
create function public.jex_server_bank_for(p_secret text, p_currency text) returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare v jsonb;
begin
  if not public._jex_server_ok(p_secret) then raise exception 'not allowed'; end if;
  select jsonb_build_object('membership', n.membership, 'base_url', l.base_url, 'access_key', l.access_key,
                            'protocol', l.protocol, 'nation', n.name)
    into v
    from public.currencies c join public.nations n on n.id = c.nation_id
    left join public.bank_links l on l.nation_id = n.id
   where c.code = upper(btrim(coalesce(p_currency, ''))) and not c.is_cwu;
  if v is null then raise exception 'unknown currency'; end if;
  return v;
end $$;

-- ================================================================ 7. admin

create function public.jex_admin_swaps(p_limit int default 100) returns jsonb
language plpgsql security definer set search_path = '' as $$
begin
  if not public._jex_is_admin() then raise exception 'JEX admins only'; end if;
  update public.swaps set status = 'expired', updated_at = now()
   where status = 'awaiting_deposit' and expires_at < now() - interval '5 minutes';
  return jsonb_build_object(
    'swaps', coalesce((select jsonb_agg(public._jex_swap_json(s) || jsonb_build_object('who', u.email) order by s.created_at desc)
                         from public.swaps s
                         left join auth.users u on u.id = s.user_id
                        where s.id in (select id from public.swaps order by created_at desc limit least(greatest(coalesce(p_limit, 100), 1), 500))), '[]'::jsonb),
    'payouts', coalesce((select jsonb_agg(jsonb_build_object(
                           'id', p.id, 'purpose', p.purpose, 'currency', c.code, 'decimals', c.decimals, 'amount', p.amount::text,
                           'to_account', p.to_account, 'status', p.status, 'attempts', p.attempts, 'last_error', p.last_error,
                           'reference', s.reference, 'created_at', p.created_at) order by p.created_at)
                          from public.payouts p join public.currencies c on c.id = p.currency_id
                          left join public.swaps s on s.id = p.swap_id
                         where p.status <> 'sent'), '[]'::jsonb),
    'held', coalesce((select jsonb_agg(jsonb_build_object(
                        'id', d.id, 'currency', c.code, 'decimals', c.decimals, 'amount', d.amount::text,
                        'reference', d.reference, 'note', d.note, 'received_at', d.received_at) order by d.recorded_at)
                       from public.deposits d join public.currencies c on c.id = d.currency_id
                      where d.status = 'held'), '[]'::jsonb));
end $$;

-- Try a failed payout again, optionally to a different account.
create function public.jex_admin_retry_payout(p_id uuid, p_to_account text default null) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  po public.payouts;
  v_acct text := nullif(upper(regexp_replace(coalesce(p_to_account, ''), '\s', '', 'g')), '');
begin
  if not public._jex_is_admin() then raise exception 'JEX admins only'; end if;
  select * into po from public.payouts where id = p_id for update;
  if po.id is null or po.status <> 'failed' then raise exception 'only a failed payout can be tried again'; end if;
  if v_acct is not null and v_acct !~ '^[A-Z0-9-]{3,60}$' then raise exception 'that isn''t an account number'; end if;
  update public.payouts set status = 'pending', attempts = 0, last_error = null, to_account = coalesce(v_acct, to_account)
   where id = po.id;
  update public.swaps set status = case po.purpose when 'swap' then 'paying' else 'refunding' end,
         status_note = null, updated_at = now()
   where id = po.swap_id;
  perform public._jex_log('payout_retried', null, (select code from public.currencies where id = po.currency_id), null,
    jsonb_build_object('to', coalesce(v_acct, po.to_account), 'amount', po.amount::text));
  perform public._jex_try_hosted_payout(po.id);
  return jsonb_build_object('ok', true);
end $$;

-- Return a held deposit (one JEX couldn't send back by itself) to an account the admin names.
create function public.jex_admin_return_deposit(p_id uuid, p_to_account text, p_reason text) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  d public.deposits;
  v_acct text := upper(regexp_replace(coalesce(p_to_account, ''), '\s', '', 'g'));
  v_payout uuid;
begin
  if not public._jex_is_admin() then raise exception 'JEX admins only'; end if;
  if char_length(btrim(coalesce(p_reason, ''))) < 5 then raise exception 'write a short reason (at least 5 characters)'; end if;
  select * into d from public.deposits where id = p_id for update;
  if d.id is null or d.status <> 'held' then raise exception 'only a held deposit can be returned'; end if;
  if v_acct !~ '^[A-Z0-9-]{3,60}$' then raise exception 'enter the account to return it to'; end if;
  update public.deposits set status = 'refunding' where id = d.id;
  insert into public.payouts (currency_id, to_account, amount, purpose, swap_id, deposit_id)
  values (d.currency_id, v_acct, d.amount, 'refund', d.swap_id, d.id)
  returning id into v_payout;
  perform public._jex_log('deposit_returned', null, (select code from public.currencies where id = d.currency_id), p_reason,
    jsonb_build_object('to', v_acct, 'amount', d.amount::text));
  perform public._jex_try_hosted_payout(v_payout);
  return jsonb_build_object('ok', true);
end $$;

-- ================================================================ 8. exact balance match

-- A bank reported what JEX's account holds. Less than the books: pause the jar straight away
-- (money is missing). More is only flagged: usually a deposit JEX hasn't picked up yet, or a
-- country's money for its jar that hasn't been booked.
create function public._jex_balance_reported(p_currency uuid, p_reported bigint) returns void
language plpgsql security definer set search_path = '' as $$
declare
  c public.currencies;
  v_expected bigint := public._jex_expected_bank_balance(p_currency);
  fmt text := 'FM999,999,999,999,990.999999';
begin
  if p_reported >= v_expected then return; end if;
  select * into c from public.currencies where id = p_currency;
  update public.pools set status = 'paused',
         paused_reason = format('Balance check: the bank says JEX''s account holds %s %s, JEX''s books say %s %s',
           rtrim(rtrim(to_char(p_reported::numeric / power(10, c.decimals), fmt), '0'), '.'), c.code,
           rtrim(rtrim(to_char(v_expected::numeric / power(10, c.decimals), fmt), '0'), '.'), c.code)
   where currency_id = p_currency and status = 'active';
end $$;

-- ================================================================ 9. updated functions
-- Exact match now (was "at least"), and connected banks must speak jex-bank/2.
create or replace function public._jex_listing_blocker(p_nation uuid, p_extra bigint) returns text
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
    if l.protocol is distinct from 'jex-bank/2' then return format('the bank speaks %s; swaps need jex-bank/2 (test the connection again once the bank has upgraded)', coalesce(l.protocol, 'nothing')); end if;
    if l.last_check_at < now() - interval '24 hours' then return 'run the connection test again (the last pass is over 24 hours old)'; end if;
    v_have := l.last_balance_minor;
  end if;
  -- Without an amount (p_extra 0): is there money for a jar beyond what JEX's books already hold?
  if coalesce(p_extra, 0) = 0 then
    if coalesce(v_have, 0) <= v_expected then
      return 'put the jar''s money into JEX''s account at the bank first';
    end if;
    return null;
  end if;
  if coalesce(v_have, 0) <> v_expected then
    return format('JEX''s account at the bank holds %s %s but must hold exactly %s (JEX''s books for this bank, including the new money)',
                  rtrim(to_char(coalesce(v_have, 0)::numeric / power(10, c.decimals), 'FM999,999,999,999,990.999999'), '.'), c.code,
                  rtrim(to_char(v_expected::numeric / power(10, c.decimals), 'FM999,999,999,999,990.999999'), '.'));
  end if;
  return null;
end $$;
-- Every jar opens 1:1 (p_starting_cwu may be left out; if given it must equal the amount).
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
  if p_currency_amount is null or p_currency_amount <= 0 then raise exception 'the amount must be more than 0'; end if;
  if p_starting_cwu is not null and p_starting_cwu <> p_currency_amount then
    raise exception 'every jar opens 1:1: % % against % CWU', p_currency_amount, c.code, p_currency_amount;
  end if;
  if p_currency_amount * power(10, c.decimals) <> trunc(p_currency_amount * power(10, c.decimals)) then
    raise exception '% has % decimal places', c.code, c.decimals;
  end if;
  v_amt := (p_currency_amount * power(10, c.decimals))::bigint;
  v_start := (p_currency_amount * 1000000)::bigint;
  if v_start > 1000000::bigint * 1000000 then raise exception 'a jar can start with at most 1,000,000 % (and 1,000,000 CWU)', c.code; end if;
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
create or replace function public._jex_move_jar(p public.pools, dc bigint, dw bigint, p_memo text) returns uuid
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
  -- Money added comes from the country (it must already be in JEX's account at the bank).
  -- Money taken out stays in that account, so it is set aside for JEX ('fees'), keeping the
  -- books equal to what the bank holds.
  if dc > 0 then
    insert into public.postings (journal_id, account_id, amount) values
      (v_journal, v_bank, -dc), (v_journal, p.currency_account_id, dc);
  elsif dc < 0 then
    insert into public.postings (journal_id, account_id, amount) values
      (v_journal, public._jex_account(c.id, 'fees'), -dc), (v_journal, p.currency_account_id, dc);
  end if;
  if dw <> 0 then
    insert into public.postings (journal_id, account_id, amount) values
      (v_journal, v_reserve.id, -dw), (v_journal, p.cwu_account_id, dw);
  end if;
  return v_journal;
end $$;
-- Jars stay 1:1 when resized (p_cwu may be left out).
create or replace function public.jex_admin_resize_pool(p_currency text, p_currency_amount numeric, p_cwu numeric, p_reason text) returns jsonb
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
  if p_currency_amount is null or p_currency_amount <= 0 then raise exception 'the amount must be more than 0'; end if;
  if p_cwu is not null and p_cwu <> p_currency_amount then
    raise exception 'jars stay 1:1: % % against % CWU', p_currency_amount, c.code, p_currency_amount;
  end if;
  if p_currency_amount * power(10, c.decimals) <> trunc(p_currency_amount * power(10, c.decimals)) then
    raise exception '% has % decimal places', c.code, c.decimals;
  end if;
  v_amt := (p_currency_amount * power(10, c.decimals))::bigint;
  v_cwu := (p_currency_amount * 1000000)::bigint;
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
create or replace function public.jex_link_record_check(p_secret text, p_code text, p_result jsonb) returns jsonb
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
    perform public._jex_balance_reported(c.id, v_minor);
  end if;
  return jsonb_build_object('ok', v_ok);
end $$;
create or replace function public.jex_api_report_statement(p_key text, p_balance text, p_as_of timestamptz default null,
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
  perform public._jex_balance_reported(c.id, v_minor);
  return jsonb_build_object(
    'currency', c.code, 'decimals', c.decimals,
    'reported_balance', v_minor::text, 'expected_balance', v_expected::text,
    'difference', (v_minor - v_expected)::text, 'matches', v_minor = v_expected);
end $$;
-- The status check now uses the floor (75% of the starting CWU).
create or replace function public.jex_ops_status() returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare
  v_cwu uuid := (select id from public.currencies where is_cwu);
  v_migration text;
begin
  if not public._jex_is_maintainer() then raise exception 'JEX maintainers only'; end if;
  if to_regclass('supabase_migrations.schema_migrations') is not null then
    execute 'select max(version) from supabase_migrations.schema_migrations' into v_migration;
  end if;

  return jsonb_build_object(
    'checked_at', now(),
    'database', jsonb_build_object(
      'postgres', current_setting('server_version'),
      'latest_migration', v_migration,
      'size_bytes', pg_database_size(current_database())),

    'integrity', jsonb_build_object(
      -- Genesis holds minus the supply; everything else must add up to exactly the supply.
      'cwu_total_micro', (select coalesce(sum(balance), 0)::text from public.accounts
                           where currency_id = v_cwu and kind <> 'cwu_genesis'),
      'cwu_expected_micro', (1000000000::bigint * 1000000)::text,
      'unbalanced_journals', (select count(*) from (
          select p.journal_id from public.postings p join public.accounts a on a.id = p.account_id
           group by p.journal_id, a.currency_id having sum(p.amount) <> 0) x),
      'overdrawn_accounts', (select count(*) from public.accounts where balance < 0 and not allow_negative),
      'jars_below_start', (select count(*) from public.pools p join public.accounts w on w.id = p.cwu_account_id
                            where w.balance < public._jex_cwu_floor(p.starting_cwu)),
      'bank_ledgers_off', (select count(*) from (
          select nation_id from bank.accounts group by nation_id having sum(balance) <> 0) x),
      'guards', (select jsonb_agg(jsonb_build_object(
                    'table', c.relnamespace::regnamespace::text || '.' || c.relname,
                    'trigger', t.tgname, 'enabled', t.tgenabled <> 'D') order by c.relname, t.tgname)
                   from pg_trigger t join pg_class c on c.oid = t.tgrelid
                  where not t.tgisinternal and c.relnamespace in ('public'::regnamespace, 'bank'::regnamespace))),

    'api', jsonb_build_object(
      'active_keys', (select count(*) from public.api_keys where revoked_at is null),
      'keys_used_24h', (select count(*) from public.api_keys where revoked_at is null and last_used_at > now() - interval '24 hours'),
      'statements_24h', (select count(*) from public.bank_statements where received_at > now() - interval '24 hours')),

    'connected', coalesce((
      select jsonb_agg(jsonb_build_object(
               'code', n.code, 'name', n.name, 'tier', n.tier, 'is_sandbox', n.is_sandbox,
               'currency', c.code, 'decimals', c.decimals,
               'jar', (select p.status from public.pools p where p.currency_id = c.id),
               'active_keys', (select count(*) from public.api_keys k where k.nation_id = n.id and k.revoked_at is null),
               'last_key_use', (select max(k.last_used_at) from public.api_keys k where k.nation_id = n.id and k.revoked_at is null),
               'expected_balance', case when c.id is null then null else
                   (select coalesce(-(select balance from public.accounts where currency_id = c.id and kind = 'member_bank'), 0))::text end,
               'last_statement', (select jsonb_build_object(
                    'reported', s.reported_minor::text, 'expected', s.expected_minor::text,
                    'matches', s.reported_minor = s.expected_minor, 'as_of', s.as_of, 'received_at', s.received_at)
                    from public.bank_statements s where s.nation_id = n.id order by s.received_at desc limit 1)
             ) order by n.name)
        from public.nations n left join public.currencies c on c.nation_id = n.id
       where n.membership = 'connected'), '[]'::jsonb),

    'hosted', coalesce((
      select jsonb_agg(jsonb_build_object(
               'code', n.code, 'name', n.name, 'tier', n.tier, 'is_sandbox', n.is_sandbox,
               'currency', c.code, 'decimals', c.decimals,
               'jar', (select p.status from public.pools p where p.currency_id = c.id),
               'has_bank', exists (select 1 from bank.accounts b where b.nation_id = n.id and b.kind = 'issuance'),
               'governors', (select count(*) from bank.staff s where s.nation_id = n.id and s.role = 'governor'),
               'staff', (select count(*) from bank.staff s where s.nation_id = n.id),
               'customers_active', (select count(*) from bank.customers u where u.nation_id = n.id and u.status = 'active'),
               'customers_pending', (select count(*) from bank.customers u where u.nation_id = n.id and u.status = 'pending'),
               'accounts', (select count(*) from bank.accounts b where b.nation_id = n.id),
               'frozen_accounts', (select count(*) from bank.accounts b where b.nation_id = n.id and b.status = 'frozen'),
               'money_supply', (select (-b.balance)::text from bank.accounts b where b.nation_id = n.id and b.kind = 'issuance'),
               'transfers_24h', (select count(*) from bank.transfers t where t.nation_id = n.id and t.created_at > now() - interval '24 hours'),
               'last_transfer_at', (select max(t.created_at) from bank.transfers t where t.nation_id = n.id),
               'theme_version', (select nb.version from public.nation_branding nb where nb.nation_id = n.id),
               'theme_updated_at', (select nb.updated_at from public.nation_branding nb where nb.nation_id = n.id)
             ) order by n.name)
        from public.nations n left join public.currencies c on c.nation_id = n.id
       where n.membership = 'hosted'), '[]'::jsonb),

    'open_applications', (select count(*) from public.membership_applications where status in ('submitted', 'reviewing')),
    'recent_incidents', coalesce((
      select jsonb_agg(jsonb_build_object('nation', n.name, 'kind', i.kind, 'severity', i.severity,
                                          'summary', i.summary, 'created_at', i.created_at) order by i.created_at desc)
        from (select * from public.incidents order by created_at desc limit 5) i
        join public.nations n on n.id = i.nation_id), '[]'::jsonb),

    'team', jsonb_build_object(
      'admins', coalesce((select jsonb_agg(u.email order by u.email) from public.jex_admins a join auth.users u on u.id = a.user_id), '[]'::jsonb),
      'maintainers', coalesce((select jsonb_agg(jsonb_build_object('email', u.email, 'added_at', m.added_at) order by u.email)
                                 from public.jex_maintainers m join auth.users u on u.id = m.user_id), '[]'::jsonb))
  );
end $$;

-- ================================================================ grants

do $$
declare f text;
begin
  foreach f in array array['_jex_cwu_floor(bigint)', '_jex_tier_limit(text)',
                           '_jex_amm_sell(numeric,numeric,bigint,integer,numeric)', '_jex_amm_buy(numeric,numeric,integer,numeric)',
                           '_jex_swap_quote(uuid,uuid,bigint)', '_jex_account(uuid,text)', '_jex_payout_done(uuid,text)',
                           '_jex_payout_failed(uuid,text,boolean)', '_jex_try_hosted_payout(uuid)', '_jex_refund(uuid,text)',
                           '_jex_process_deposit(uuid)', '_jex_record_deposit(uuid,text,bigint,text,text,timestamptz,text)',
                           '_jex_hosted_deposit()', '_jex_deposit_account(uuid)', '_jex_swap_json(public.swaps)',
                           '_jex_balance_reported(uuid,bigint)'] loop
    execute format('revoke all on function public.%s from public, anon, authenticated', f);
  end loop;
  foreach f in array array['jex_swap_create(text,text,text,text,text,integer)', 'jex_swap_get(text)', 'jex_my_swaps()',
                           'jex_admin_swaps(integer)', 'jex_admin_retry_payout(uuid,text)', 'jex_admin_return_deposit(uuid,text,text)'] loop
    execute format('revoke all on function public.%s from public, anon', f);
    execute format('grant execute on function public.%s to authenticated', f);
  end loop;
  -- Server and bank calls come in with the publishable key only; they check a secret or an API key themselves.
  foreach f in array array['jex_server_banks_to_poll(text,text,boolean)', 'jex_server_record_deposits(text,text,jsonb)',
                           'jex_server_pending_payouts(text,text)', 'jex_server_payout_result(text,uuid,boolean,text,text,boolean)',
                           'jex_server_bank_for(text,text)', 'jex_api_deposit(text,text,text,text,text,timestamptz)'] loop
    execute format('revoke all on function public.%s from public', f);
    execute format('grant execute on function public.%s to anon, authenticated', f);
  end loop;
end $$;
