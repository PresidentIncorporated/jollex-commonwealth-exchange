-- Each hosted bank can have its own browser-tab icon (favicon), chosen by its governors
-- in Console -> Branding. Without one, the JEX icon shows.
-- Same rules as currency pictures: small raster files only, type checked from the bytes, no SVG.

create table bank.site_icons (
  nation_id   uuid primary key references public.nations(id) on delete cascade,
  mime        text check (mime in ('image/png', 'image/jpeg', 'image/webp', 'image/gif', 'image/x-icon')),
  data        bytea check (octet_length(data) between 16 and 262144),
  updated_by  uuid,
  updated_at  timestamptz not null default now(),
  -- Both empty = the icon was removed.
  check ((mime is null) = (data is null))
);
alter table bank.site_icons enable row level security;

-- p_data is base64; null goes back to the JEX icon.
create function public.cb_set_icon(p_nation text, p_data text default null) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  n public.nations := bank._nation(p_nation);
  v bytea;
  v_mime text;
begin
  perform bank._require_staff(n.id, 'governor');
  if p_data is not null then
    begin
      v := decode(p_data, 'base64');
    exception when others then
      raise exception 'that file couldn''t be read';
    end;
    if octet_length(v) > 262144 then raise exception 'the icon must be 256 KB or smaller'; end if;
    v_mime := case
      when substring(v from 1 for 8) = '\x89504e470d0a1a0a'::bytea then 'image/png'
      when substring(v from 1 for 3) = '\xffd8ff'::bytea then 'image/jpeg'
      when substring(v from 1 for 4) = '\x52494646'::bytea and substring(v from 9 for 4) = '\x57454250'::bytea then 'image/webp'
      when substring(v from 1 for 4) = '\x47494638'::bytea then 'image/gif'
      when substring(v from 1 for 4) = '\x00000100'::bytea then 'image/x-icon'
    end;
    if v_mime is null or octet_length(v) < 16 then raise exception 'use a PNG, ICO, JPEG, WebP or GIF picture'; end if;
  end if;
  insert into bank.site_icons (nation_id, mime, data, updated_by)
  values (n.id, v_mime, v, auth.uid())
  on conflict (nation_id) do update set mime = excluded.mime, data = excluded.data,
         updated_by = excluded.updated_by, updated_at = now();
  perform bank._log(n.id, case when v is null then 'remove_icon' else 'set_icon' end, null, null, null);
  return jsonb_build_object('ok', true);
end $$;

-- Public: the icon itself (served by /bank/<code>/icon).
create function public.bank_icon(p_nation text) returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare n public.nations := bank._nation(p_nation);
begin
  return (select jsonb_build_object('mime', i.mime, 'data', encode(i.data, 'base64'))
            from bank.site_icons i where i.nation_id = n.id and i.data is not null);
end $$;

-- Unchanged except for icon_v: the icon's version, null when the bank has none.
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
    'icon_v', (select (extract(epoch from i.updated_at) * 1000)::bigint
                 from bank.site_icons i where i.nation_id = n.id and i.data is not null),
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

revoke all on function public.cb_set_icon(text, text) from public, anon;
grant execute on function public.cb_set_icon(text, text) to authenticated;
revoke all on function public.bank_icon(text) from public;
grant execute on function public.bank_icon(text) to anon, authenticated;
