-- The Banks tab: every member country's bank, with its website when it has one.
-- Test countries only for JEX admins, as in exchange_bank_sites (which gives the links).
create or replace function public.exchange_banks() returns jsonb
language sql stable security definer set search_path = '' as $$
  select coalesce(jsonb_agg(jsonb_build_object(
           'code', n.code, 'country', n.name, 'membership', n.membership, 'is_sandbox', n.is_sandbox,
           'currency_code', c.code, 'currency_name', c.name,
           'bank_name', case when n.membership = 'hosted'
             then coalesce(b.theme ->> 'displayName', 'Bank of ' || regexp_replace(n.name, '\s*\(.*\)$', ''))
             else coalesce(l.bank_name, n.name || ' central bank') end,
           'url', s.sites ->> n.code) order by n.name), '[]'::jsonb)
    from public.nations n
    cross join (select public.exchange_bank_sites() as sites) s
    left join public.currencies c on c.nation_id = n.id
    left join public.bank_links l on l.nation_id = n.id
    left join public.nation_branding b on b.nation_id = n.id
   where not n.is_sandbox or public._jex_is_admin()
$$;
revoke all on function public.exchange_banks() from public;
grant execute on function public.exchange_banks() to anon, authenticated;
