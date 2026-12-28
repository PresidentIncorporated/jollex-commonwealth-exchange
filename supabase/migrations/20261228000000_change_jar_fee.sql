-- Directors can change a jar's fee after it has opened. New quotes use the new fee at once; a swap already waiting
-- for its payment still goes through only if the person gets at least the minimum they were quoted, else it is refunded.
create function public.jex_admin_set_pool_fee(p_currency text, p_fee_bps int, p_reason text) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  c public.currencies;
  p public.pools;
begin
  perform public._jex_require('director');
  if p_fee_bps is null or p_fee_bps not between 0 and 1000 then raise exception 'the fee must be 0%% to 10%%'; end if;
  if char_length(btrim(coalesce(p_reason, ''))) < 5 then raise exception 'write a short reason (at least 5 characters)'; end if;
  select * into c from public.currencies where code = upper(btrim(p_currency)) and not is_cwu;
  select * into p from public.pools where currency_id = c.id for update;
  if p.id is null then raise exception 'that jar doesn''t exist'; end if;
  if p.fee_bps = p_fee_bps then raise exception 'that is already the jar''s fee'; end if;
  update public.pools set fee_bps = p_fee_bps where id = p.id;
  perform public._jex_log('jar_fee_changed', (select code from public.nations where id = c.nation_id), c.code, p_reason,
    jsonb_build_object('from', (p.fee_bps::numeric / 100)::float8 || '%', 'to', (p_fee_bps::numeric / 100)::float8 || '%'));
  return jsonb_build_object('ok', true);
end $$;
revoke all on function public.jex_admin_set_pool_fee(text, int, text) from public, anon;
grant execute on function public.jex_admin_set_pool_fee(text, int, text) to authenticated;
