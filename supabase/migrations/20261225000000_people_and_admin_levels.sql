-- 1. JEX admin levels instead of all-or-nothing:
--      viewer   sees every admin page, changes nothing
--      reviewer + decides membership applications, pauses a jar
--      manager  + countries, their people, levels, live/test, bank connections, API keys, reopening a jar, retrying payouts
--      director + jar money, sending money to a new account, removing countries, the JEX team
--    _jex_is_admin() still means "any level" and is used for reading.
-- 2. Each country has one lead representative (handed over when the leadership changes). The lead,
--    the hosted bank's governors and JEX managers add and remove representatives; the lead and JEX
--    managers also appoint governors and hand over the lead.

-- ------------------------------------------------------------------ admin levels
-- People who are admins today keep full power; new ones start at the lowest level.
alter table public.jex_admins add column if not exists level text not null default 'director'
  check (level in ('viewer', 'reviewer', 'manager', 'director'));
alter table public.jex_admins alter column level set default 'viewer';
alter table public.jex_admins add column if not exists added_by uuid;

create or replace function public._jex_level_rank(p_level text) returns int
language sql immutable set search_path = '' as $$
  select coalesce(array_position(array['viewer', 'reviewer', 'manager', 'director'], p_level), 0)
$$;

create or replace function public._jex_admin_level() returns text
language sql stable security definer set search_path = '' as $$
  select level from public.jex_admins where user_id = auth.uid()
$$;

create or replace function public._jex_has_level(p_level text) returns boolean
language sql stable security definer set search_path = '' as $$
  select public._jex_level_rank(public._jex_admin_level()) >= greatest(public._jex_level_rank(p_level), 1)
$$;

create or replace function public._jex_require(p_level text) returns void
language plpgsql stable security definer set search_path = '' as $$
begin
  if not public._jex_is_admin() then raise exception 'JEX admins only'; end if;
  if not public._jex_has_level(p_level) then
    raise exception 'this needs the % level; you are a %', initcap(p_level), initcap(public._jex_admin_level());
  end if;
end $$;

-- Give each changing admin function its level. The bodies stay as they are in this database; only
-- the "is an admin" check at the top is swapped.
do $$
declare
  r record;
  f record;
  v_old constant text := 'if not public._jex_is_admin() then raise exception ''JEX admins only''; end if;';
  v_def text;
begin
  for r in select * from (values
      ('jex_admin_review', '''reviewer'''),
      ('jex_admin_set_pool_status', 'case when p_status = ''paused'' then ''reviewer'' else ''manager'' end'),
      ('jex_admin_add_nation', '''manager'''),
      ('jex_admin_edit_nation', '''manager'''),
      ('jex_admin_set_tier', '''manager'''),
      ('jex_admin_set_sandbox', '''manager'''),
      ('jex_admin_issue_api_key', '''manager'''),
      ('jex_admin_revoke_api_key', '''manager'''),
      ('jex_admin_retry_payout', 'case when nullif(btrim(p_to_account), '''') is null then ''manager'' else ''director'' end'),
      ('jex_admin_return_deposit', '''director'''),
      ('jex_admin_open_pool', '''director'''),
      ('jex_admin_resize_pool', '''director'''),
      ('jex_admin_restore_pool', '''director'''),
      ('jex_admin_remove_country', '''director'''),
      ('jex_admin_set_maintainer', '''director''')) v(fn, lvl)
  loop
    if not exists (select 1 from pg_proc where pronamespace = 'public'::regnamespace and proname = r.fn) then
      raise exception 'missing function %', r.fn;
    end if;
    for f in select oid from pg_proc where pronamespace = 'public'::regnamespace and proname = r.fn loop
      v_def := pg_get_functiondef(f.oid);
      if position('public._jex_require(' in v_def) > 0 then continue; end if;
      if position(v_old in v_def) = 0 then raise exception 'no admin check found in %', r.fn; end if;
      execute replace(v_def, v_old, 'perform public._jex_require(' || r.lvl || ');');
    end loop;
  end loop;

  v_def := pg_get_functiondef('public.jex_setup_hosted_bank(text,text)'::regprocedure);
  execute regexp_replace(v_def, 'if auth\.uid\(\) is null or not exists \(select 1 from public\.jex_admins[^;]*then\s*raise exception ''JEX operators only'';\s*end if;',
                         'perform public._jex_require(''manager'');
  if public._jex_self_appoint(n.id, (select id from auth.users where lower(email) = lower(btrim(p_governor_email)))) then raise exception ''a JEX director has to appoint you''; end if;');
  if pg_get_functiondef('public.jex_setup_hosted_bank(text,text)'::regprocedure) !~ '_jex_require' then
    raise exception 'jex_setup_hosted_bank was not updated';
  end if;

  v_def := pg_get_functiondef('public.jex_me()'::regprocedure);
  if v_def !~ 'admin_level' then
    if position('''is_admin'', public._jex_is_admin(),' in v_def) = 0 then raise exception 'jex_me has changed'; end if;
    execute replace(v_def, '''is_admin'', public._jex_is_admin(),',
                    '''is_admin'', public._jex_is_admin(), ''admin_level'', public._jex_admin_level(),');
  end if;
end $$;

create or replace function public.jex_admin_team() returns jsonb
language plpgsql stable security definer set search_path = '' as $$
begin
  perform public._jex_require('viewer');
  return (select jsonb_agg(jsonb_build_object('id', a.user_id, 'email', u.email, 'level', a.level,
                                              'added_at', a.added_at, 'you', a.user_id = auth.uid())
                           order by public._jex_level_rank(a.level) desc, u.email)
            from public.jex_admins a join auth.users u on u.id = a.user_id);
end $$;

-- Add someone, change their level, or remove them (p_level null). Nobody changes their own level,
-- so there is always at least one director.
create or replace function public.jex_admin_team_set(p_email text, p_level text) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  v_user uuid;
  v_email text := lower(btrim(coalesce(p_email, '')));
  v_was text;
begin
  lock table public.jex_admins in share row exclusive mode;  -- two directors can't demote each other at once
  perform public._jex_require('director');
  if p_level is not null and public._jex_level_rank(p_level) = 0 then raise exception 'unknown level'; end if;
  select id into v_user from auth.users where lower(email) = v_email;
  if v_user is null then raise exception 'no JEX login with that email; they need to sign up first'; end if;
  if v_user = auth.uid() then raise exception 'you can''t change your own level; ask another director'; end if;
  select level into v_was from public.jex_admins where user_id = v_user;
  if p_level is null then
    if v_was is null then raise exception 'they aren''t on the JEX team'; end if;
    delete from public.jex_admins where user_id = v_user;
  else
    insert into public.jex_admins (user_id, level, added_by) values (v_user, p_level, auth.uid())
    on conflict (user_id) do update set level = excluded.level;
  end if;
  perform public._jex_log(case when p_level is null then 'admin_removed' when v_was is null then 'admin_added' else 'admin_level_changed' end,
                          null, null, null, jsonb_build_object('email', v_email, 'from', v_was, 'to', p_level));
  return jsonb_build_object('ok', true);
end $$;

-- ------------------------------------------------------------------ who may do what for a country
alter table public.nation_reps add column if not exists is_lead boolean not null default false;
create unique index if not exists nation_reps_one_lead on public.nation_reps (nation_id) where is_lead;

-- Existing countries: the first representative leads.
update public.nation_reps r set is_lead = true
 where not exists (select 1 from public.nation_reps x where x.nation_id = r.nation_id and x.is_lead)
   and r.user_id = (select y.user_id from public.nation_reps y where y.nation_id = r.nation_id order by y.added_at, y.user_id limit 1);

-- The first representative of a country becomes its lead.
create or replace function public._jex_first_rep_leads() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  perform 1 from public.nations where id = new.nation_id for update;
  if not exists (select 1 from public.nation_reps where nation_id = new.nation_id and is_lead) then
    new.is_lead := true;
  end if;
  return new;
end $$;
create or replace trigger reps_first_leads before insert on public.nation_reps
  for each row execute function public._jex_first_rep_leads();

-- Changing a country: its representatives, governors, and JEX managers (not viewers or reviewers).
create or replace function public._jex_can_manage_nation(p_nation uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select public._jex_has_level('manager')
      or exists (select 1 from public.nation_reps where nation_id = p_nation and user_id = auth.uid())
      or exists (select 1 from bank.staff where nation_id = p_nation and user_id = auth.uid() and role = 'governor');
$$;

-- Looking at a country: the same people plus every JEX admin.
create or replace function public._jex_nation_for_read(p_code text) returns public.nations
language plpgsql stable security definer set search_path = '' as $$
declare n public.nations;
begin
  select * into n from public.nations where code = upper(btrim(coalesce(p_code, '')));
  if n.id is null or not (public._jex_is_admin() or public._jex_can_manage_nation(n.id)) then
    raise exception 'you don''t manage that country';
  end if;
  return n;
end $$;

create or replace function public._jex_currency_visible(p_currency uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.currencies c join public.nations n on n.id = c.nation_id
                  where c.id = p_currency and (not n.is_sandbox or public._jex_is_admin() or public._jex_can_manage_nation(n.id)));
$$;

create or replace function public._jex_leads_nation(p_nation uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select public._jex_has_level('manager')
      or exists (select 1 from public.nation_reps where nation_id = p_nation and user_id = auth.uid() and is_lead);
$$;

create or replace function public._jex_can_manage_people(p_nation uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select public._jex_leads_nation(p_nation)
      or exists (select 1 from bank.staff where nation_id = p_nation and user_id = auth.uid() and role = 'governor');
$$;

do $$
declare v_def text;
begin
  v_def := pg_get_functiondef('public.jex_country(text)'::regprocedure);
  if v_def !~ '_jex_nation_for_read' then
    if v_def !~ '_jex_nation_for\(' then raise exception 'jex_country has changed'; end if;
    execute replace(v_def, 'public._jex_nation_for(', 'public._jex_nation_for_read(');
  end if;
  -- Setting up the bank names a governor, so an ordinary representative can't do it.
  v_def := pg_get_functiondef('public.jex_country_setup_bank(text,text)'::regprocedure);
  if v_def !~ '_jex_can_manage_people' then
    if position('  if n.membership <> ''hosted'' then' in v_def) = 0 then raise exception 'jex_country_setup_bank has changed'; end if;
    execute replace(v_def, '  if n.membership <> ''hosted'' then',
      '  if not public._jex_can_manage_people(n.id) then raise exception ''only the lead representative, a governor or the JEX team can do that''; end if;
  if public._jex_self_appoint(n.id, coalesce((select id from auth.users where lower(email) = v_email), auth.uid())) then raise exception ''a JEX director has to appoint you''; end if;
  if n.membership <> ''hosted'' then');
  end if;
end $$;

-- A JEX manager who has no role in a country can't give themselves one; a director can.
create or replace function public._jex_self_appoint(p_nation uuid, p_user uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select p_user = auth.uid() and public._jex_admin_level() = 'manager'
     and not exists (select 1 from public.nation_reps where nation_id = p_nation and user_id = p_user and is_lead)
     and not exists (select 1 from bank.staff where nation_id = p_nation and user_id = p_user and role = 'governor');
$$;

-- ------------------------------------------------------------------ people of a country
create or replace function public.jex_country_people(p_code text) returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare
  n public.nations := public._jex_nation_for_read(p_code);
  -- Full emails for those who manage the people and for the JEX team; others see them masked.
  v_full boolean := public._jex_is_admin() or public._jex_can_manage_people(n.id);
begin
  return jsonb_build_object(
    'can_manage', public._jex_can_manage_nation(n.id),
    'can_people', public._jex_can_manage_people(n.id),
    'can_lead', public._jex_leads_nation(n.id),
    'has_bank', exists (select 1 from bank.accounts where nation_id = n.id and kind = 'issuance'),
    'reps', coalesce((select jsonb_agg(jsonb_build_object('id', r.user_id, 'you', r.user_id = auth.uid(), 'lead', r.is_lead,
                               'email', case when v_full or r.user_id = auth.uid() then u.email else public._jex_mask_email(u.email) end,
                               'added_at', r.added_at) order by r.is_lead desc, u.email)
                        from public.nation_reps r join auth.users u on u.id = r.user_id where r.nation_id = n.id), '[]'::jsonb),
    'governors', coalesce((select jsonb_agg(jsonb_build_object('id', s.user_id, 'you', s.user_id = auth.uid(),
                               'email', case when v_full or s.user_id = auth.uid() then u.email else public._jex_mask_email(u.email) end,
                               'added_at', s.added_at) order by u.email)
                             from bank.staff s join auth.users u on u.id = s.user_id
                            where s.nation_id = n.id and s.role = 'governor'), '[]'::jsonb));
end $$;

create or replace function public.jex_country_add_rep(p_code text, p_email text) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  n public.nations := public._jex_nation_for(p_code);
  v_user uuid;
begin
  if not public._jex_can_manage_people(n.id) then raise exception 'only the lead representative, a governor or the JEX team can do that'; end if;
  select id into v_user from auth.users where lower(email) = lower(btrim(coalesce(p_email, '')));
  if v_user is null then raise exception 'no JEX login with that email; they need to sign up first'; end if;
  if public._jex_self_appoint(n.id, v_user) then raise exception 'a JEX director has to appoint you'; end if;
  if exists (select 1 from public.nation_reps where nation_id = n.id and user_id = v_user) then
    raise exception 'they are already a representative';
  end if;
  insert into public.nation_reps (nation_id, user_id, added_by) values (n.id, v_user, auth.uid());
  return jsonb_build_object('ok', true);
end $$;

create or replace function public.jex_country_remove_rep(p_code text, p_user uuid) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  n public.nations := public._jex_nation_for(p_code);
  r public.nation_reps;
begin
  perform 1 from public.nations where id = n.id for update;
  -- Anyone may step down themselves.
  if p_user is distinct from auth.uid() and not public._jex_can_manage_people(n.id) then
    raise exception 'only the lead representative, a governor or the JEX team can do that';
  end if;
  select * into r from public.nation_reps where nation_id = n.id and user_id = p_user;
  if r.user_id is null then raise exception 'they aren''t a representative'; end if;
  if r.is_lead and (not public._jex_has_level('manager')
                    or exists (select 1 from public.nation_reps where nation_id = n.id and user_id <> p_user)) then
    raise exception 'this is the lead representative: hand the lead over to someone else first';
  end if;
  delete from public.nation_reps where nation_id = n.id and user_id = p_user;
  return jsonb_build_object('ok', true);
end $$;

create or replace function public.jex_country_hand_over(p_code text, p_user uuid) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  n public.nations := public._jex_nation_for(p_code);
  v_from text;
begin
  perform 1 from public.nations where id = n.id for update;
  if not public._jex_leads_nation(n.id) then raise exception 'only the lead representative or the JEX team can hand over the lead'; end if;
  if not exists (select 1 from public.nation_reps where nation_id = n.id and user_id = p_user) then
    raise exception 'add them as a representative first';
  end if;
  if public._jex_self_appoint(n.id, p_user) then raise exception 'a JEX director has to appoint you'; end if;
  select u.email into v_from from public.nation_reps r join auth.users u on u.id = r.user_id where r.nation_id = n.id and r.is_lead;
  update public.nation_reps set is_lead = false where nation_id = n.id and is_lead;
  update public.nation_reps set is_lead = true where nation_id = n.id and user_id = p_user;
  perform public._jex_log('lead_handed_over', n.code, null, null,
    jsonb_build_object('from', v_from, 'to', (select email from auth.users where id = p_user)));
  return jsonb_build_object('ok', true);
end $$;

-- p_on true: make the person with this email a governor. False: remove the governor p_user.
create or replace function public.jex_country_set_governor(p_code text, p_email text, p_user uuid, p_on boolean) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  n public.nations := public._jex_nation_for(p_code);
  v_user uuid := p_user;
  v_email text;
begin
  perform 1 from public.nations where id = n.id for update;
  if not public._jex_leads_nation(n.id) then raise exception 'only the lead representative or the JEX team can appoint governors here'; end if;
  if n.membership <> 'hosted' or not exists (select 1 from bank.accounts where nation_id = n.id and kind = 'issuance') then
    raise exception 'this country has no hosted bank yet';
  end if;
  if p_on then
    select id into v_user from auth.users where lower(email) = lower(btrim(coalesce(p_email, '')));
    if v_user is null then raise exception 'no login with that email; they need to sign up first (on JEX or at the bank)'; end if;
    if public._jex_self_appoint(n.id, v_user) then raise exception 'a JEX director has to appoint you'; end if;
    insert into bank.staff (nation_id, user_id, role, added_by) values (n.id, v_user, 'governor', auth.uid())
    on conflict (nation_id, user_id) do update set role = 'governor';
  else
    if not exists (select 1 from bank.staff where nation_id = n.id and user_id = v_user and role = 'governor') then
      raise exception 'they aren''t a governor';
    end if;
    if not exists (select 1 from bank.staff where nation_id = n.id and user_id <> v_user and role = 'governor') then
      raise exception 'a bank needs at least one governor: appoint the new one first';
    end if;
    delete from bank.staff where nation_id = n.id and user_id = v_user;
  end if;
  select lower(email) into v_email from auth.users where id = v_user;
  perform bank._log(n.id, case when p_on then 'set_staff' else 'remove_staff' end, v_user::text, null,
                    jsonb_build_object('email', v_email, 'role', case when p_on then 'governor' end, 'from_jex', true));
  perform public._jex_log(case when p_on then 'bank_governor_added' else 'bank_governor_removed' end, n.code, null, null,
                          jsonb_build_object('governor', v_email));
  return jsonb_build_object('ok', true);
end $$;

-- The old admin function follows the same rules now.
create or replace function public.jex_admin_set_rep(p_code text, p_email text, p_on boolean) returns jsonb
language plpgsql security definer set search_path = '' as $$
begin
  perform public._jex_require('manager');
  if p_on then return public.jex_country_add_rep(p_code, p_email); end if;
  return public.jex_country_remove_rep(p_code, (select id from auth.users where lower(email) = lower(btrim(coalesce(p_email, '')))));
end $$;

do $$
declare f text;
begin
  foreach f in array array['_jex_level_rank(text)', '_jex_admin_level()', '_jex_has_level(text)', '_jex_require(text)',
      '_jex_nation_for_read(text)', '_jex_leads_nation(uuid)', '_jex_can_manage_people(uuid)', '_jex_self_appoint(uuid,uuid)',
      '_jex_first_rep_leads()'] loop
    execute format('revoke all on function public.%s from public, anon, authenticated', f);
  end loop;
  foreach f in array array['jex_admin_team()', 'jex_admin_team_set(text,text)', 'jex_country_people(text)',
      'jex_country_add_rep(text,text)', 'jex_country_remove_rep(text,uuid)', 'jex_country_hand_over(text,uuid)',
      'jex_country_set_governor(text,text,uuid,boolean)'] loop
    execute format('revoke all on function public.%s from public, anon', f);
    execute format('grant execute on function public.%s to authenticated', f);
  end loop;
end $$;
