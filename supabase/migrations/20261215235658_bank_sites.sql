-- Hosted banks run themselves: a country's representatives set up its bank from Your country
-- (no JEX admin needed), and the bank's staff build its public website in the console.
--
-- The website is data, not code: a validated JSON document (headline, notice, home sections,
-- extra pages, contact details). Text only: no HTML, CSS or scripts, ever. The site draws it
-- with the nation's theme. Every published version is kept in bank.site_history.
--
-- Addresses: /bank/<code> for now. Later each bank gets <code>.<bank domain>; nothing here
-- depends on the address.

-- ================================================================ tables

create table bank.site_content (
  nation_id  uuid primary key references public.nations(id) on delete cascade,
  content    jsonb not null,
  version    int not null default 1,
  updated_by uuid,
  updated_at timestamptz not null default now()
);

create table bank.site_history (
  id         bigint generated always as identity primary key,
  nation_id  uuid not null references public.nations(id) on delete cascade,
  version    int not null,
  content    jsonb not null,
  published_by uuid,
  published_at timestamptz not null default now()
);
create index site_history_nation on bank.site_history (nation_id, version desc);

alter table bank.site_content enable row level security;
alter table bank.site_history enable row level security;

-- Version goes up on every publish. (BEFORE triggers also fire for an insert that turns into
-- an update on conflict, so the copy into the history is made AFTER, from the row as saved.)
create function bank._site_version() returns trigger
language plpgsql set search_path = '' as $$
begin
  if tg_op = 'UPDATE' then new.version := old.version + 1; else new.version := 1; end if;
  new.updated_at := now();
  return new;
end $$;
create trigger site_content_version before insert or update on bank.site_content
  for each row execute function bank._site_version();

create function bank._site_keep() returns trigger
language plpgsql set search_path = '' as $$
begin
  insert into bank.site_history (nation_id, version, content, published_by)
  values (new.nation_id, new.version, new.content, new.updated_by);
  return null;
end $$;
create trigger site_content_keep after insert or update on bank.site_content
  for each row execute function bank._site_keep();

-- History is append-only.
create function bank._site_history_locked() returns trigger
language plpgsql set search_path = '' as $$
begin
  if current_setting('jex.purge', true) = 'on' and current_user = 'postgres' then
    return case when tg_op = 'DELETE' then old else new end;
  end if;
  raise exception 'website history can''t be changed';
end $$;
create trigger site_history_locked before update or delete on bank.site_history
  for each row execute function bank._site_history_locked();

-- ================================================================ validation

-- One short text field: trimmed, at most p_max characters, no control characters except new lines.
create function bank._site_text(p jsonb, p_key text, p_max int, p_required boolean default false) returns text
language plpgsql immutable set search_path = '' as $$
declare v text;
begin
  if p is null or not (p ? p_key) or jsonb_typeof(p -> p_key) = 'null' then
    v := '';
  elsif jsonb_typeof(p -> p_key) <> 'string' then
    raise exception '% must be text', p_key;
  else
    v := btrim(replace(p ->> p_key, E'\r', ''));
  end if;
  if v ~ '[\x01-\x09\x0b-\x1f\x7f]' then raise exception '% has characters that can''t be shown', p_key; end if;
  if char_length(v) > p_max then raise exception '% is too long (at most % characters)', p_key, p_max; end if;
  if p_required and v = '' then raise exception '% is needed', p_key; end if;
  return v;
end $$;

-- Checks a website document and returns it cleaned up (only known fields, trimmed text).
create function bank._site_clean(p jsonb) returns jsonb
language plpgsql immutable set search_path = '' as $$
declare
  it jsonb;
  sections jsonb := '[]';
  pages jsonb := '[]';
  slugs text[] := '{}';
  v_slug text;
  v_tone text;
begin
  if p is null or jsonb_typeof(p) <> 'object' then raise exception 'the website could not be read'; end if;
  if length(p::text) > 100000 then raise exception 'the website is too big'; end if;

  if p ? 'sections' and jsonb_typeof(p -> 'sections') <> 'array' then raise exception 'sections must be a list'; end if;
  if jsonb_array_length(coalesce(p -> 'sections', '[]')) > 8 then raise exception 'the home page can have at most 8 sections'; end if;
  for it in select * from jsonb_array_elements(coalesce(p -> 'sections', '[]')) loop
    sections := sections || jsonb_build_array(jsonb_build_object(
      'title', bank._site_text(it, 'title', 80, true),
      'body', bank._site_text(it, 'body', 3000)));
  end loop;

  if p ? 'pages' and jsonb_typeof(p -> 'pages') <> 'array' then raise exception 'pages must be a list'; end if;
  if jsonb_array_length(coalesce(p -> 'pages', '[]')) > 8 then raise exception 'the website can have at most 8 extra pages'; end if;
  for it in select * from jsonb_array_elements(coalesce(p -> 'pages', '[]')) loop
    v_slug := lower(bank._site_text(it, 'slug', 40, true));
    if v_slug !~ '^[a-z0-9]+(-[a-z0-9]+)*$' then
      raise exception 'page address "%" may only use letters, numbers and dashes', v_slug;
    end if;
    if v_slug = any (array['console', 'signin', 'signup', 'signout', 'auth', 'accounts', 'send', 'p']) then
      raise exception 'page address "%" is taken by the bank itself', v_slug;
    end if;
    if v_slug = any (slugs) then raise exception 'two pages have the address "%"', v_slug; end if;
    slugs := slugs || v_slug;
    pages := pages || jsonb_build_array(jsonb_build_object(
      'slug', v_slug,
      'title', bank._site_text(it, 'title', 60, true),
      'body', bank._site_text(it, 'body', 10000),
      'in_menu', coalesce((it ->> 'in_menu')::boolean, true)));
  end loop;

  v_tone := coalesce(p -> 'notice' ->> 'tone', 'info');
  if v_tone not in ('info', 'warn') then raise exception 'the notice must be info or warn'; end if;

  return jsonb_build_object(
    'hero', jsonb_build_object(
      'title', bank._site_text(p -> 'hero', 'title', 100),
      'text', bank._site_text(p -> 'hero', 'text', 500)),
    'notice', jsonb_build_object(
      'text', bank._site_text(p -> 'notice', 'text', 280),
      'tone', v_tone),
    'sections', sections,
    'pages', pages,
    'contact', jsonb_build_object(
      'email', bank._site_text(p -> 'contact', 'email', 120),
      'phone', bank._site_text(p -> 'contact', 'phone', 40),
      'address', bank._site_text(p -> 'contact', 'address', 300),
      'hours', bank._site_text(p -> 'contact', 'hours', 200)),
    'show_rate', coalesce((p ->> 'show_rate')::boolean, true));
end $$;

-- ================================================================ functions

-- Public: what the bank's website shows (with the bank's details and today's rate against CWU).
create or replace function public.bank_site(p_nation text) returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare
  n public.nations := bank._nation(p_nation);
  c public.currencies := bank._currency(n.id);
  s bank.site_content;
begin
  select * into s from bank.site_content where nation_id = n.id;
  return jsonb_build_object(
    'nation', jsonb_build_object('code', n.code, 'name', n.name, 'sandbox', n.is_sandbox,
                                 'suspended', n.tier = 'suspended'),
    'currency', case when c.id is null then null else
                jsonb_build_object('code', c.code, 'name', c.name, 'symbol', c.symbol, 'decimals', c.decimals) end,
    'theme', (select theme from public.nation_branding where nation_id = n.id),
    'signups_open', n.signups_open,
    'set_up', exists (select 1 from bank.accounts where nation_id = n.id and kind = 'issuance'),
    'content', s.content,
    'content_version', s.version,
    'content_updated_at', s.updated_at,
    -- CWU per one unit of the currency, from its jar (null if it isn't listed or is paused).
    'rate', (select jsonb_build_object('currency_reserve', ca.balance::text, 'cwu_reserve', wa.balance::text)
               from public.pools p join public.accounts ca on ca.id = p.currency_account_id
               join public.accounts wa on wa.id = p.cwu_account_id
              where p.currency_id = c.id and p.status = 'active')
  );
end $$;

-- Governors publish the website (checked and cleaned first).
create function public.cb_publish_site(p_nation text, p_content jsonb) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  n public.nations := bank._nation(p_nation);
  v_clean jsonb;
  v_version int;
begin
  perform bank._require_staff(n.id, 'governor');
  v_clean := bank._site_clean(p_content);
  insert into bank.site_content (nation_id, content, updated_by) values (n.id, v_clean, auth.uid())
  on conflict (nation_id) do update set content = excluded.content, updated_by = excluded.updated_by
  returning version into v_version;
  perform bank._log(n.id, 'publish_site', null, null, jsonb_build_object('version', v_version));
  return jsonb_build_object('version', v_version);
end $$;

-- Staff: earlier versions of the website.
create function public.cb_site_history(p_nation text) returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare n public.nations := bank._nation(p_nation);
begin
  perform bank._require_staff(n.id, 'viewer');
  return coalesce((select jsonb_agg(jsonb_build_object('version', h.version, 'published_at', h.published_at,
                                                       'by', u.email, 'content', h.content) order by h.version desc)
                     from (select * from bank.site_history where nation_id = n.id order by version desc limit 20) h
                     left join auth.users u on u.id = h.published_by), '[]'::jsonb);
end $$;

-- A country's representative (or a JEX admin) sets up its hosted bank. The governor is the
-- person doing it unless another login's email is given. Safe to run again: it only adds
-- what's missing and (re)makes that person a governor.
create function public.jex_country_setup_bank(p_code text, p_governor_email text default null) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  n public.nations := public._jex_nation_for(p_code);
  v_user uuid;
  v_email text := nullif(lower(btrim(coalesce(p_governor_email, ''))), '');
  k text;
  v_new boolean;
begin
  if n.membership <> 'hosted' then raise exception '% runs its own central bank, so it doesn''t get a hosted one', n.name; end if;
  if n.tier = 'suspended' then raise exception '% is suspended', n.name; end if;
  if bank._currency(n.id) is null then raise exception 'add the country''s currency first (ask the JEX team)'; end if;
  if v_email is null then
    v_user := auth.uid();
    select lower(email) into v_email from auth.users where id = v_user;
  else
    select id into v_user from auth.users where lower(email) = v_email;
    if v_user is null then raise exception 'there''s no login for %: they need to sign up first (on JEX or at the bank)', v_email; end if;
  end if;
  v_new := not exists (select 1 from bank.accounts where nation_id = n.id and kind = 'issuance');
  foreach k in array array['issuance', 'treasury', 'jex'] loop
    if not exists (select 1 from bank.accounts where nation_id = n.id and kind = k) then
      insert into bank.accounts (nation_id, number, kind) values (n.id, bank._new_number(n.id), k);
    end if;
  end loop;
  insert into bank.staff (nation_id, user_id, role, added_by) values (n.id, v_user, 'governor', auth.uid())
  on conflict (nation_id, user_id) do update set role = 'governor';
  -- A starter website so the bank's address shows something from day one.
  if not exists (select 1 from bank.site_content where nation_id = n.id) then
    insert into bank.site_content (nation_id, content, updated_by)
    values (n.id, bank._site_clean(jsonb_build_object(
      'hero', jsonb_build_object('title', 'Banking for ' || regexp_replace(n.name, '\s*\(.*\)$', ''),
                                 'text', 'Open an account online, send money to anyone at the bank, and swap with other currencies on the Jollex Commonwealth Exchange.'),
      'sections', jsonb_build_array(
        jsonb_build_object('title', 'Open an account', 'body', 'Sign up with your email, then send your details. The central bank checks them and opens your checking account.'),
        jsonb_build_object('title', 'Send money', 'body', 'Pay anyone with an account here using their account number.')))), auth.uid());
  end if;
  perform bank._log(n.id, case when v_new then 'setup_bank' else 'add_governor' end, v_email, null,
                    jsonb_build_object('by_representative', true));
  perform public._jex_log(case when v_new then 'bank_set_up' else 'bank_governor_added' end, n.code, null, null,
                          jsonb_build_object('governor', v_email));
  return jsonb_build_object('ok', true, 'new', v_new, 'governor', v_email);
end $$;

-- ================================================================ grants

revoke all on function bank._site_text(jsonb, text, integer, boolean) from public, anon, authenticated;
revoke all on function bank._site_clean(jsonb) from public, anon, authenticated;
revoke all on function public.cb_publish_site(text, jsonb) from public, anon;
grant execute on function public.cb_publish_site(text, jsonb) to authenticated;
revoke all on function public.cb_site_history(text) from public, anon;
grant execute on function public.cb_site_history(text) to authenticated;
revoke all on function public.jex_country_setup_bank(text, text) from public, anon;
grant execute on function public.jex_country_setup_bank(text, text) to authenticated;
revoke all on function public.bank_site(text) from public;
grant execute on function public.bank_site(text) to anon, authenticated;
