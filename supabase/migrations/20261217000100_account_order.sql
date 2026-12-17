-- Customers choose the order of their own accounts (overview tiles, menu tabs, "from" lists).
-- Stored on each account as `position`; accounts without one (new ones) come last, oldest first.

alter table bank.accounts add column if not exists position smallint;

-- Same as before, ordered by the customer's choice.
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
      'national_id', c.national_id, 'created_at', c.created_at) end,
    'accounts', case when c.status in ('active', 'frozen') then (
      select coalesce(jsonb_agg(bank._account_json(a) order by a.position nulls last, a.created_at), '[]'::jsonb)
        from bank.accounts a where a.customer_id = c.id) else '[]'::jsonb end,
    'recent', case when c.status in ('active', 'frozen') then bank._history(ids, 10) else '[]'::jsonb end
  );
end $$;

-- Put my accounts in this order. The list must be exactly my accounts, each once.
create function public.bank_order_accounts(p_nation text, p_ids uuid[]) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  n public.nations := bank._nation(p_nation);
  c bank.customers := bank._my_customer(n.id);
  mine uuid[];
begin
  if c.id is null or c.status not in ('active', 'frozen') then raise exception 'you don''t bank here'; end if;
  select coalesce(array_agg(id order by id), '{}') into mine from bank.accounts where customer_id = c.id;
  if p_ids is null or cardinality(p_ids) <> cardinality(mine)
     or (select array_agg(x order by x) from (select distinct unnest(p_ids) x) d) is distinct from mine then
    raise exception 'that list doesn''t match your accounts: reload and try again';
  end if;
  update bank.accounts a set position = o.i - 1
    from unnest(p_ids) with ordinality o(id, i)
   where a.id = o.id and a.customer_id = c.id;
  return jsonb_build_object('ok', true);
end $$;

revoke all on function public.bank_order_accounts(text, uuid[]) from public, anon;
grant execute on function public.bank_order_accounts(text, uuid[]) to authenticated;
