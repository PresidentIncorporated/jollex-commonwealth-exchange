-- Removing things: a whole test country, and a currency's picture. Kept apart from
-- 20261214000000_jar_admin.sql because they delete rows (the Supabase MCP refuses those,
-- so this file is run in the SQL editor). Uses the jex.purge switch from that migration.

-- ---------------------------------------------------------------- remove a test country

-- Deletes a test country and everything it has: its currency, jar, ledger accounts and
-- entries, bank link, keys, statements, representatives, branding, incidents and hosted bank.
-- CWU that went into its jar goes back to the Reserve, so the supply stays one billion.
-- Live countries can't be removed. p_confirm must be the country code.
create or replace function public.jex_admin_remove_country(p_code text, p_confirm text) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  n public.nations;
  c public.currencies;
  v_pool public.pools;
  v_accounts uuid[];
  v_journals uuid[];
  v_reserve uuid;
begin
  if not public._jex_is_admin() then raise exception 'JEX admins only'; end if;
  select * into n from public.nations where code = upper(btrim(coalesce(p_code, ''))) for update;
  if n.id is null then raise exception 'unknown country'; end if;
  if upper(btrim(coalesce(p_confirm, ''))) <> n.code then raise exception 'type the country code (%) to confirm', n.code; end if;
  if not n.is_sandbox then raise exception '% is live; only test countries can be removed', n.name; end if;
  if exists (select 1 from public.accounts a join public.currencies cc on cc.id = a.currency_id
              where a.for_nation_id = n.id and cc.nation_id is distinct from n.id) then
    raise exception '% holds accounts in other currencies; it can''t be removed', n.name;
  end if;

  select * into c from public.currencies where nation_id = n.id;
  select * into v_pool from public.pools where currency_id = c.id;
  select id into v_reserve from public.accounts where kind = 'cwu_reserve';
  select coalesce(array_agg(id), '{}') into v_accounts from public.accounts
   where currency_id = c.id or id = v_pool.cwu_account_id;
  select coalesce(array_agg(distinct journal_id), '{}') into v_journals from public.postings where account_id = any(v_accounts);
  if exists (select 1 from public.postings where journal_id = any(v_journals)
              and not (account_id = any(v_accounts)) and account_id <> v_reserve) then
    raise exception '%''s ledger entries touch other countries'' accounts; it can''t be removed', n.name;
  end if;

  perform set_config('jex.purge', 'on', true);
  -- CWU those entries took from (or gave to) the Reserve goes back.
  update public.accounts set balance = balance - coalesce((
           select sum(amount) from public.postings where journal_id = any(v_journals) and account_id = v_reserve), 0)
   where id = v_reserve;
  delete from public.postings where journal_id = any(v_journals);
  delete from public.journal_entries where id = any(v_journals);
  delete from public.pools where currency_id = c.id;
  delete from public.currency_logos where currency_id = c.id;
  delete from public.accounts where id = any(v_accounts);

  delete from public.bank_statements where nation_id = n.id;
  delete from public.api_keys where nation_id = n.id;
  delete from public.bank_links where nation_id = n.id;
  delete from public.nation_reps where nation_id = n.id;
  delete from public.nation_branding_history where nation_id = n.id;
  delete from public.nation_branding where nation_id = n.id;
  delete from public.incidents where nation_id = n.id;
  delete from bank.transfers where nation_id = n.id;
  delete from bank.actions where nation_id = n.id;
  delete from bank.accounts where nation_id = n.id;
  delete from bank.customers where nation_id = n.id;
  delete from bank.staff where nation_id = n.id;
  delete from public.currencies where id = c.id;
  delete from public.nations where id = n.id;
  perform set_config('jex.purge', 'off', true);

  perform public._jex_log('country_removed', n.code, c.code, null,
    jsonb_build_object('name', n.name, 'ledger entries removed', cardinality(v_journals)));
  return jsonb_build_object('ok', true);
end $$;

create or replace function public.jex_country_remove_logo(p_code text) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare n public.nations := public._jex_nation_for(p_code);
begin
  delete from public.currency_logos where currency_id = (select id from public.currencies where nation_id = n.id);
  return jsonb_build_object('ok', true);
end $$;

revoke all on function public.jex_admin_remove_country(text, text) from public, anon;
grant execute on function public.jex_admin_remove_country(text, text) to authenticated;
revoke all on function public.jex_country_remove_logo(text) from public, anon;
grant execute on function public.jex_country_remove_logo(text) to authenticated;
