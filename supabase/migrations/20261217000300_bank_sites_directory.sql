-- Where each member's bank lives on the web, for links on the exchange and Members pages.
-- * Hosted banks: their site on JEX, /bank/<code> (once set up).
-- * Connected banks: the public website the country gives (nations.bank_website), if any.
--   Representatives set it on Your country (jex_country_set_bank_website).

alter table public.nations add column if not exists bank_website text
  check (bank_website is null or (bank_website ~ '^https://[^[:space:]]+[.][^[:space:]]+$' and char_length(bank_website) <= 300));

-- { "XA": "/bank/xa", "JF": "https://bank.jollaria.org", … }. Test countries only for JEX admins.
create or replace function public.exchange_bank_sites() returns jsonb
language sql stable security definer set search_path = '' as $$
  select coalesce(jsonb_object_agg(n.code, s.url), '{}'::jsonb)
    from public.nations n
    cross join lateral (
      select case
               when n.membership = 'hosted'
                    and exists (select 1 from bank.accounts a where a.nation_id = n.id and a.kind = 'issuance')
                 then '/bank/' || lower(n.code)
               when n.membership = 'connected' then n.bank_website
             end as url) s
   where s.url is not null
     and (not n.is_sandbox or public._jex_is_admin())
$$;

create or replace function public.jex_country_set_bank_website(p_code text, p_url text) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  n public.nations := public._jex_nation_for(p_code);
  v_url text := nullif(rtrim(btrim(coalesce(p_url, '')), '/'), '');
begin
  if n.membership <> 'connected' then raise exception 'hosted banks already have their site on JEX'; end if;
  if v_url is not null and (v_url !~ '^https://[^[:space:]]+[.][^[:space:]]+$' or char_length(v_url) > 300) then
    raise exception 'enter the bank''s website, starting with https://';
  end if;
  update public.nations set bank_website = v_url where id = n.id;
  return jsonb_build_object('ok', true, 'bank_website', v_url);
end $$;

revoke all on function public.exchange_bank_sites() from public;
grant execute on function public.exchange_bank_sites() to anon, authenticated;
revoke all on function public.jex_country_set_bank_website(text, text) from public, anon;
grant execute on function public.jex_country_set_bank_website(text, text) to authenticated;
