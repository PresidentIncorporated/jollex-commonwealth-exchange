-- Trusted countries have no trading limit (decided 2026-12-28; was 1,000,000 paid-in CWU).
-- Null means "no limit": the check in _jex_swap_quote (paid-in > limit) is then never true.
-- An unknown level still gets 0. Same as TIER_RULES in @jex/core.
create or replace function public._jex_tier_limit(p_tier text) returns bigint
language sql immutable set search_path = '' as $$
  select case p_tier
    when 'trusted' then null
    when 'member' then 100000::bigint * 1000000
    when 'probation' then 10000::bigint * 1000000
    else 0::bigint
  end
$$;
