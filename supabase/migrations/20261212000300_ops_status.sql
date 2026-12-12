-- Status page for JEX developers and digital maintainers: health of the ledger, the API,
-- connected members' links, hosted banks, and who maintains what.
-- Maintainers can see status but can't change money, members or keys (that stays with admins).

create table public.jex_maintainers (
  user_id  uuid primary key references auth.users(id) on delete cascade,
  added_at timestamptz not null default now(),
  added_by uuid
);
alter table public.jex_maintainers enable row level security;

create function public._jex_is_maintainer() returns boolean
language sql stable security definer set search_path = '' as $$
  select public._jex_is_admin()
      or exists (select 1 from public.jex_maintainers where user_id = auth.uid());
$$;

create or replace function public.jex_me() returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare v_email text;
begin
  if auth.uid() is null then return null; end if;
  select email into v_email from auth.users where id = auth.uid();
  return jsonb_build_object(
    'email', v_email,
    'is_admin', public._jex_is_admin(),
    'is_maintainer', public._jex_is_maintainer(),
    'applications', coalesce((
      select jsonb_agg(public._jex_application_json(a) order by a.created_at desc)
      from public.membership_applications a where a.user_id = auth.uid()), '[]'::jsonb)
  );
end $$;

create function public.jex_ops_status() returns jsonb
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
                            where w.balance < p.starting_cwu),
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

create function public.jex_admin_set_maintainer(p_email text, p_on boolean) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare v_user uuid;
begin
  if not public._jex_is_admin() then raise exception 'JEX admins only'; end if;
  select id into v_user from auth.users where lower(email) = lower(btrim(coalesce(p_email, '')));
  if v_user is null then raise exception 'no JEX login with that email; they need to sign up first'; end if;
  if p_on then
    insert into public.jex_maintainers (user_id, added_by) values (v_user, auth.uid()) on conflict do nothing;
  else
    delete from public.jex_maintainers where user_id = v_user;
  end if;
  return jsonb_build_object('ok', true);
end $$;

do $$
declare f text;
begin
  revoke all on function public._jex_is_maintainer() from public, anon, authenticated;
  foreach f in array array['jex_ops_status()', 'jex_admin_set_maintainer(text,boolean)'] loop
    execute format('revoke all on function public.%s from public, anon', f);
    execute format('grant execute on function public.%s to authenticated', f);
  end loop;
end $$;
