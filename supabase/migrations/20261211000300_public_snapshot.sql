-- Public, read-only view of the exchange for the main website.
--
-- Everything returned here is meant to be public (the proposal promises public prices,
-- member levels and report cards). Tables stay closed under RLS; this SECURITY DEFINER
-- function is the only door, and it only reads.
--
-- Amounts are returned as strings of minor units (bigint can exceed JavaScript's safe
-- integer range), together with each currency's `decimals`.

create function public.exchange_public_snapshot() returns jsonb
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
               'code', n.code,
               'name', n.name,
               'membership', n.membership,
               'tier', n.tier,
               'joined_at', n.joined_at,
               'suspension_reason', n.suspension_reason,
               'currency_code', c.code,
               'incidents', (select count(*) from public.incidents i where i.nation_id = n.id),
               'serious_incidents', (select count(*) from public.incidents i
                                      where i.nation_id = n.id and i.severity = 'serious')
             ) order by n.joined_at, n.name)
        from public.nations n
        left join public.currencies c on c.nation_id = n.id
    ), '[]'::jsonb),
    'markets', coalesce((
      select jsonb_agg(jsonb_build_object(
               'code', c.code,
               'name', c.name,
               'symbol', c.symbol,
               'decimals', c.decimals,
               'nation_code', n.code,
               'nation_name', n.name,
               'tier', n.tier,
               'status', p.status,
               'fee_bps', p.fee_bps,
               'currency_reserve', ca.balance::text,
               'cwu_reserve', wa.balance::text,
               'starting_cwu', p.starting_cwu::text,
               'paid_in_cwu', greatest(wa.balance - p.starting_cwu, 0)::text,
               'opened_at', p.opened_at
             ) order by c.code)
        from public.pools p
        join public.currencies c on c.id = p.currency_id
        join public.nations n on n.id = c.nation_id
        join public.accounts ca on ca.id = p.currency_account_id
        join public.accounts wa on wa.id = p.cwu_account_id
    ), '[]'::jsonb),
    'incidents', coalesce((
      select jsonb_agg(x order by x->>'created_at' desc)
        from (
          select jsonb_build_object(
                   'id', i.id,
                   'nation_code', n.code,
                   'nation_name', n.name,
                   'kind', i.kind,
                   'severity', i.severity,
                   'summary', i.summary,
                   'decision', i.decision,
                   'nation_response', i.nation_response,
                   'supersedes', i.supersedes,
                   'created_at', i.created_at
                 ) as x
            from public.incidents i
            join public.nations n on n.id = i.nation_id
           order by i.created_at desc
           limit 100
        ) recent
    ), '[]'::jsonb)
  )
$$;

revoke all on function public.exchange_public_snapshot() from public;
grant execute on function public.exchange_public_snapshot() to anon, authenticated;
