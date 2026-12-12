-- Membership applications from countries that want to join JEX, plus the JEX site's
-- own login (same Supabase Auth, separate cookie from the hosted banks).
--
-- Applicants sign in on the JEX site and send one application at a time. Only JEX
-- admins (public.jex_admins) can see and review applications for now.
-- Approving an application does not create the nation: onboarding stays manual.

-- New members start as Members (100,000 CWU trading limit). Probation is a step down.
alter table public.nations alter column tier set default 'member';

create table public.membership_applications (
  id              uuid primary key default gen_random_uuid(),
  user_id         uuid references auth.users(id) on delete set null,
  contact_email   text not null,
  contact_name    text not null check (char_length(contact_name) between 2 and 120),
  contact_role    text not null check (char_length(contact_role) between 2 and 120),
  country_name    text not null check (char_length(country_name) between 2 and 120),
  website         text not null check (website ~ '^https?://[^[:space:]]+[.][^[:space:]]+$' and char_length(website) <= 300),
  founded         text not null check (char_length(founded) between 2 and 60),
  citizens        integer not null check (citizens between 1 and 100000000),
  government      text not null check (char_length(government) between 20 and 2000),
  currency_name   text not null check (char_length(currency_name) between 1 and 60),
  currency_code   text not null check (currency_code ~ '^[A-Z]{3}$'),
  bank_mode       text not null check (bank_mode in ('hosted', 'connected', 'undecided')),
  vouching_member text check (char_length(vouching_member) <= 120),
  rule_changes    text check (char_length(rule_changes) <= 2000),
  notes           text check (char_length(notes) <= 2000),
  status          text not null default 'submitted'
                  check (status in ('submitted', 'reviewing', 'approved', 'declined', 'withdrawn')),
  review_note     text check (char_length(review_note) <= 2000),
  reviewed_by     uuid references auth.users(id) on delete set null,
  reviewed_at     timestamptz,
  created_at      timestamptz not null default now(),
  updated_at      timestamptz not null default now()
);
create index membership_applications_user_idx on public.membership_applications (user_id, created_at desc);
create index membership_applications_status_idx on public.membership_applications (status, created_at desc);
alter table public.membership_applications enable row level security;
-- No policies: access only through the functions below.

create function public._jex_is_admin() returns boolean
language sql stable security definer set search_path = '' as $$
  select auth.uid() is not null and exists (select 1 from public.jex_admins where user_id = auth.uid())
$$;

create function public._jex_application_json(a public.membership_applications) returns jsonb
language sql stable set search_path = '' as $$
  select to_jsonb(a) - 'user_id' - 'reviewed_by'
$$;

-- The signed-in person on the JEX site: email, whether they are an admin, their applications.
create function public.jex_me() returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare v_email text;
begin
  if auth.uid() is null then return null; end if;
  select email into v_email from auth.users where id = auth.uid();
  return jsonb_build_object(
    'email', v_email,
    'is_admin', public._jex_is_admin(),
    'applications', coalesce((
      select jsonb_agg(public._jex_application_json(a) order by a.created_at desc)
      from public.membership_applications a where a.user_id = auth.uid()), '[]'::jsonb)
  );
end $$;

create function public.jex_apply(p jsonb) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  v_email text;
  v_id uuid;
  v_citizens integer;
  t text;
begin
  if auth.uid() is null then raise exception 'sign in first'; end if;
  select email into v_email from auth.users where id = auth.uid();
  if exists (select 1 from public.membership_applications
             where user_id = auth.uid() and status in ('submitted', 'reviewing')) then
    raise exception 'you already have an application waiting for review';
  end if;
  if (select count(*) from public.membership_applications
      where user_id = auth.uid() and created_at > now() - interval '1 day') >= 3 then
    raise exception 'too many applications today, try again tomorrow';
  end if;
  foreach t in array array['contact_name', 'contact_role', 'country_name', 'website', 'founded',
                           'citizens', 'government', 'currency_name', 'currency_code', 'bank_mode'] loop
    if nullif(btrim(coalesce(p ->> t, '')), '') is null then
      raise exception 'please fill in %', replace(t, '_', ' ');
    end if;
  end loop;
  begin
    v_citizens := (p ->> 'citizens')::integer;
  exception when others then
    raise exception 'citizens must be a whole number';
  end;
  begin
    insert into public.membership_applications (
      user_id, contact_email, contact_name, contact_role, country_name, website, founded, citizens,
      government, currency_name, currency_code, bank_mode, vouching_member, rule_changes, notes)
    values (
      auth.uid(), v_email, btrim(p ->> 'contact_name'), btrim(p ->> 'contact_role'), btrim(p ->> 'country_name'),
      btrim(p ->> 'website'), btrim(p ->> 'founded'), v_citizens, btrim(p ->> 'government'),
      btrim(p ->> 'currency_name'), upper(btrim(p ->> 'currency_code')), p ->> 'bank_mode',
      nullif(btrim(coalesce(p ->> 'vouching_member', '')), ''),
      nullif(btrim(coalesce(p ->> 'rule_changes', '')), ''),
      nullif(btrim(coalesce(p ->> 'notes', '')), ''))
    returning id into v_id;
  exception when check_violation then
    raise exception 'please check your answers: %', case
      when sqlerrm ~ 'website' then 'the website must start with http:// or https://'
      when sqlerrm ~ 'currency_code' then 'the currency code must be 3 letters, like AUR'
      when sqlerrm ~ 'government' then 'tell us about your government in 20 to 2000 characters'
      when sqlerrm ~ 'citizens' then 'citizens must be at least 1'
      when sqlerrm ~ 'bank_mode' then 'choose hosted, connected or not sure yet'
      else 'one of the answers is too short or too long' end;
  end;
  return jsonb_build_object('id', v_id);
end $$;

create function public.jex_withdraw_application(p_id uuid) returns jsonb
language plpgsql security definer set search_path = '' as $$
begin
  update public.membership_applications set status = 'withdrawn', updated_at = now()
   where id = p_id and user_id = auth.uid() and status in ('submitted', 'reviewing');
  if not found then raise exception 'that application can''t be withdrawn'; end if;
  return jsonb_build_object('ok', true);
end $$;

create function public.jex_admin_applications(p_status text default null) returns jsonb
language plpgsql stable security definer set search_path = '' as $$
begin
  if not public._jex_is_admin() then raise exception 'JEX admins only'; end if;
  return coalesce((
    select jsonb_agg(public._jex_application_json(a) order by a.created_at desc)
    from public.membership_applications a
    where p_status is null or a.status = p_status), '[]'::jsonb);
end $$;

create function public.jex_admin_application(p_id uuid) returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare r jsonb;
begin
  if not public._jex_is_admin() then raise exception 'JEX admins only'; end if;
  select public._jex_application_json(a) ||
         jsonb_build_object('reviewed_by_email', (select email from auth.users u where u.id = a.reviewed_by))
    into r from public.membership_applications a where a.id = p_id;
  if r is null then raise exception 'application not found'; end if;
  return r;
end $$;

create function public.jex_admin_review(p_id uuid, p_status text, p_note text default null) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare a public.membership_applications;
begin
  if not public._jex_is_admin() then raise exception 'JEX admins only'; end if;
  if p_status not in ('reviewing', 'approved', 'declined') then raise exception 'unknown decision'; end if;
  select * into a from public.membership_applications where id = p_id for update;
  if a.id is null then raise exception 'application not found'; end if;
  if a.status in ('approved', 'declined', 'withdrawn') then raise exception 'this application is already closed'; end if;
  if a.user_id = auth.uid() then raise exception 'you can''t review your own application'; end if;
  if p_status = 'declined' and char_length(btrim(coalesce(p_note, ''))) < 5 then
    raise exception 'write a short reason when declining';
  end if;
  update public.membership_applications
     set status = p_status, review_note = nullif(btrim(coalesce(p_note, '')), ''),
         reviewed_by = auth.uid(), reviewed_at = now(), updated_at = now()
   where id = p_id;
  return jsonb_build_object('ok', true);
end $$;

revoke all on function public._jex_is_admin() from public, anon, authenticated;
revoke all on function public._jex_application_json(public.membership_applications) from public, anon, authenticated;
do $$
declare f text;
begin
  foreach f in array array['jex_me()', 'jex_apply(jsonb)', 'jex_withdraw_application(uuid)',
                           'jex_admin_applications(text)', 'jex_admin_application(uuid)',
                           'jex_admin_review(uuid,text,text)'] loop
    execute format('revoke all on function public.%s from public, anon', f);
    execute format('grant execute on function public.%s to authenticated', f);
  end loop;
end $$;
