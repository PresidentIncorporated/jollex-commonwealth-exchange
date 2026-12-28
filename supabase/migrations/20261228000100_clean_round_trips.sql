-- Swaps that come back clean (mirror of quoteCrossSwap / leastInput in @jex/core amm.ts).
-- 1. A payout is a whole number of the currency's smallest unit, so the swap only takes the least money that buys
--    that payout. Nothing extra is left in the jar.
-- 2. When neither jar has a fee and a swap puts both jars back at their set sizes, it restores them exactly. Rounding
--    could otherwise keep the last unit or two. It never pays more than was put in: both jars end holding what they opened with.

create function public._jex_swap_math(xa numeric, ya numeric, p_set_a numeric, p_start_a bigint, p_fee_a int,
                                      xb numeric, yb numeric, p_set_b numeric, p_start_b bigint, p_fee_b int, p_in numeric,
                                      out amount_in bigint, out cwu bigint, out amount_out bigint, out capped boolean)
language plpgsql immutable set search_path = '' as $$
declare s record;
begin
  s := public._jex_amm_sell(xa, ya, p_start_a, p_fee_a, p_in);
  amount_in := s.amount_in; cwu := s.amount_out; capped := s.capped; amount_out := 0;
  if cwu <= 0 then return; end if;
  amount_out := public._jex_amm_buy(xb, yb, p_fee_b, cwu);
  if not capped and p_fee_a = 0 and p_fee_b = 0 and xa + p_in = p_set_a and ya > p_start_a
     and ya + yb = p_start_a::numeric + p_start_b and xb - p_set_b between amount_out and amount_out + 2 and xb > p_set_b then
    cwu := ya - p_start_a;
    amount_out := xb - p_set_b;
  end if;
end $$;

create or replace function public._jex_swap_quote(p_from uuid, p_to uuid, p_amount bigint) returns jsonb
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
  t record;
  lo bigint; hi bigint; mid bigint;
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
  s := public._jex_swap_math(xa, ya, pa.set_currency, pa.starting_cwu, pa.fee_bps, xb, yb, pb.set_currency, pb.starting_cwu, pb.fee_bps, p_amount);
  if s.cwu <= 0 then
    return jsonb_build_object('error', format('no CWU can leave the %s jar right now', ca.code));
  end if;
  if s.capped then
    return jsonb_build_object('error', format('the %s jar can''t take that much right now: at most %s %s',
      ca.code, rtrim(rtrim(to_char(s.amount_in::numeric / power(10, ca.decimals), 'FM999,999,999,999,990.999999'), '0'), '.'), ca.code));
  end if;
  if s.amount_out <= 0 then return jsonb_build_object('error', 'that amount is too small'); end if;
  if greatest(yb + s.cwu - pb.starting_cwu, 0) > public._jex_tier_limit(nb.tier) then
    return jsonb_build_object('error', format('%s has reached its trading limit, so buying %s is paused', nb.name, cb.code));
  end if;
  -- The least that buys the same payout (offered when a swap is started; a deposit is always used in full).
  lo := 1; hi := p_amount;
  while lo < hi loop
    mid := lo + (hi - lo) / 2;
    t := public._jex_swap_math(xa, ya, pa.set_currency, pa.starting_cwu, pa.fee_bps, xb, yb, pb.set_currency, pb.starting_cwu, pb.fee_bps, mid);
    if t.amount_out >= s.amount_out then hi := mid; else lo := mid + 1; end if;
  end loop;
  return jsonb_build_object('amount_in', p_amount, 'least_in', hi, 'cwu', s.cwu, 'amount_out', s.amount_out);
end $$;

revoke all on function public._jex_swap_math(numeric, numeric, numeric, bigint, int, numeric, numeric, numeric, bigint, int, numeric) from public, anon, authenticated;

-- Starting a swap asks for that least amount.
do $$
declare
  v_def text := pg_get_functiondef('public.jex_swap_create(text,text,text,text,text,integer)'::regprocedure);
  v_line text := 'if q ? ''error'' then raise exception ''%'', q ->> ''error''; end if;';
begin
  if (length(v_def) - length(replace(v_def, v_line, ''))) / length(v_line) <> 1 then raise exception 'jex_swap_create has changed'; end if;
  execute replace(v_def, v_line, v_line || ' v_amt := (q ->> ''least_in'')::bigint;');
end $$;
