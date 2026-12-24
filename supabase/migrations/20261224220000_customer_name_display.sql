-- Customers choose how other people see their name on payments and account lookups:
-- 'initial' = "First L." (default, as before) or 'full' = their full name.
-- Bank staff consoles keep showing the full name (they verify customers).

alter table bank.customers
  add column if not exists name_display text not null default 'initial'
    constraint customers_name_display_check check (name_display in ('initial', 'full'));

-- Name shown for the other side of a payment.
create or replace function bank._party_name(p_account uuid) returns text
language sql stable set search_path = '' as $$
  select case a.kind
           when 'treasury' then 'Central bank treasury'
           when 'issuance' then 'Money issued'
           when 'jex' then 'Jollex Commonwealth Exchange'
           else case when c.name_display = 'full' then btrim(c.full_name)
                     else bank._public_name(c.full_name) end
         end
    from bank.accounts a left join bank.customers c on c.id = a.customer_id
   where a.id = p_account
$$;

create or replace function public.bank_set_name_display(p_nation text, p_choice text) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  n public.nations := bank._nation(p_nation);
  c bank.customers := bank._my_customer(n.id);
begin
  if c.id is null then raise exception 'open an account with this bank first'; end if;
  if p_choice not in ('initial', 'full') then raise exception 'choose how your name is shown'; end if;
  update bank.customers set name_display = p_choice where id = c.id;
  return jsonb_build_object('ok', true, 'name_display', p_choice,
    'shown_as', case when p_choice = 'full' then btrim(c.full_name) else bank._public_name(c.full_name) end);
end $$;

revoke all on function public.bank_set_name_display(text, text) from public, anon;
grant execute on function public.bank_set_name_display(text, text) to authenticated;

-- The signed-in person's relationship with this one bank (adds name_display).
create or replace function public.bank_me(p_nation text) returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare
  n public.nations := bank._nation(p_nation);
  c bank.customers := bank._my_customer(n.id);
  ids uuid[];
begin
  if auth.uid() is null then raise exception 'sign in first'; end if;
  select coalesce(array_agg(id), '{}') into ids from bank.accounts where customer_id = c.id;
  return jsonb_build_object(
    'staff_role', bank._role(n.id),
    'customer', case when c.id is null then null else jsonb_build_object(
      'id', c.id, 'full_name', c.full_name, 'status', c.status, 'status_note', c.status_note,
      'national_id', c.national_id, 'created_at', c.created_at, 'name_display', c.name_display) end,
    'accounts', case when c.status in ('active', 'frozen') then (
      select coalesce(jsonb_agg(bank._account_json(a) order by a.created_at), '[]'::jsonb)
        from bank.accounts a where a.customer_id = c.id) else '[]'::jsonb end,
    'recent', case when c.status in ('active', 'frozen') then bank._history(ids, 10) else '[]'::jsonb end
  );
end $$;
