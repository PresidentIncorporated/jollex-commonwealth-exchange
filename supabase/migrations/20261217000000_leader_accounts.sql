-- Leaders bank without applying.
--
-- At a hosted bank, its governors and officers and the country's JEX representatives get a
-- customer record and a checking account automatically, instead of applying to their own bank
-- (staff can't decide their own application anyway). This happens when someone becomes one of
-- them, when the bank is set up, and once now for everyone who already is.
--
-- * No customer record yet  -> an active one is made (the bank's "signups open" setting doesn't apply).
-- * Pending or declined     -> approved.
-- * Frozen or closed        -> left alone: that was a decision by the bank.
-- * Active with no accounts -> a checking account is opened. Someone who closed their accounts keeps them closed.
-- Viewers are not included: they only look.

-- The name to bank under: from their JEX membership application if they sent one,
-- else from their login's profile, else made from their email address.
create function bank._leader_name(p_user uuid) returns text
language sql stable set search_path = '' as $$
  select left(coalesce(
    (select btrim(a.contact_name) from public.membership_applications a
      where a.user_id = p_user order by a.created_at desc limit 1),
    nullif(btrim(u.raw_user_meta_data ->> 'full_name'), ''),
    nullif(btrim(u.raw_user_meta_data ->> 'name'), ''),
    case when length(btrim(initcap(regexp_replace(split_part(u.email, '@', 1), '[._+-]+', ' ', 'g')))) >= 2
         then btrim(initcap(regexp_replace(split_part(u.email, '@', 1), '[._+-]+', ' ', 'g')))
         else u.email end,
    'Bank leader'), 120)
    from auth.users u where u.id = p_user
$$;

create function bank._ensure_leader_account(p_nation uuid, p_user uuid, p_why text) returns void
language plpgsql set search_path = '' as $$
declare
  c bank.customers;
  a bank.accounts;
  v_name text;
begin
  -- Only hosted banks that are set up.
  if not exists (select 1 from public.nations where id = p_nation and membership = 'hosted') then return; end if;
  if not exists (select 1 from bank.accounts where nation_id = p_nation and kind = 'issuance') then return; end if;
  if not exists (select 1 from auth.users where id = p_user) then return; end if;

  select * into c from bank.customers where nation_id = p_nation and user_id = p_user for update;
  if c.id is null then
    v_name := bank._leader_name(p_user);
    insert into bank.customers (nation_id, user_id, full_name, email, status, status_note, decided_at)
    values (p_nation, p_user, v_name, (select email from auth.users where id = p_user), 'active',
            'Opened automatically: ' || p_why, now())
    returning * into c;
    perform bank._log(p_nation, 'auto_customer', c.id::text, p_why, jsonb_build_object('name', v_name));
  elsif c.status in ('pending', 'rejected') then
    update bank.customers set status = 'active', status_note = 'Approved automatically: ' || p_why,
           decided_at = now(), decided_by = null
     where id = c.id returning * into c;
    perform bank._log(p_nation, 'auto_approve_customer', c.id::text, p_why);
  elsif c.status <> 'active' then
    return;
  end if;

  if not exists (select 1 from bank.accounts where customer_id = c.id) then
    a := bank._open_account(p_nation, c.id, 'checking');
    perform bank._log(p_nation, 'auto_open_account', c.id::text, p_why, jsonb_build_object('account', a.number));
  end if;
end $$;

-- Everyone who leads this nation's bank.
create function bank._ensure_leader_accounts(p_nation uuid) returns void
language plpgsql set search_path = '' as $$
declare l record;
begin
  for l in
    select s.user_id, 'bank ' || s.role as why from bank.staff s
     where s.nation_id = p_nation and s.role in ('governor', 'officer')
    union all
    select nr.user_id, 'country representative' from public.nation_reps nr
     where nr.nation_id = p_nation
       and not exists (select 1 from bank.staff s where s.nation_id = nr.nation_id and s.user_id = nr.user_id
                                                    and s.role in ('governor', 'officer'))
  loop
    perform bank._ensure_leader_account(p_nation, l.user_id, l.why);
  end loop;
end $$;

-- New or promoted governors and officers.
create function bank._staff_leader_account() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  if new.role in ('governor', 'officer') then
    perform bank._ensure_leader_account(new.nation_id, new.user_id, 'bank ' || new.role);
  end if;
  return null;
end $$;
create trigger staff_leader_account after insert or update of role on bank.staff
  for each row execute function bank._staff_leader_account();

-- New country representatives.
create function bank._rep_leader_account() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  perform bank._ensure_leader_account(new.nation_id, new.user_id, 'country representative');
  return null;
end $$;
create trigger reps_leader_account after insert on public.nation_reps
  for each row execute function bank._rep_leader_account();

-- A bank being set up: representatives added before it existed get their accounts now.
create function bank._setup_leader_accounts() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  perform bank._ensure_leader_accounts(new.nation_id);
  return null;
end $$;
create trigger accounts_setup_leaders after insert on bank.accounts
  for each row when (new.kind = 'issuance') execute function bank._setup_leader_accounts();

revoke all on function bank._leader_name(uuid) from public;
revoke all on function bank._ensure_leader_account(uuid, uuid, text) from public;
revoke all on function bank._ensure_leader_accounts(uuid) from public;
revoke all on function bank._staff_leader_account() from public;
revoke all on function bank._rep_leader_account() from public;
revoke all on function bank._setup_leader_accounts() from public;

-- Everyone who already leads a bank.
do $$
declare n record;
begin
  for n in select id from public.nations where membership = 'hosted' loop
    perform bank._ensure_leader_accounts(n.id);
  end loop;
end $$;
