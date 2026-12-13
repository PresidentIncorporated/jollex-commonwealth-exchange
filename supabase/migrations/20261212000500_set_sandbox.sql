-- Let JEX admins change a country's test status after it was added.
-- Test countries (is_sandbox) are hidden from the public snapshot and the API.
create or replace function public.jex_admin_set_sandbox(p_nation text, p_on boolean) returns jsonb
language plpgsql security definer set search_path = '' as $$
begin
  if not public._jex_is_admin() then raise exception 'JEX admins only'; end if;
  if p_on is null then raise exception 'say whether it is a test country'; end if;
  update public.nations set is_sandbox = p_on where code = upper(btrim(p_nation));
  if not found then raise exception 'unknown country'; end if;
  return jsonb_build_object('ok', true, 'is_sandbox', p_on);
end $$;

revoke all on function public.jex_admin_set_sandbox(text, boolean) from public, anon;
grant execute on function public.jex_admin_set_sandbox(text, boolean) to authenticated;
