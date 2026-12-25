-- Test data for the LOCAL test database only (pnpm nas:reset). Never run this on production.
-- Logins (password for all: sandbox-pass-1):
--   admin@jex.test       JEX operator (jex_admins)
--   governor@aurelia.test governor of XA Aurelia
--   alice@aurelia.test    approved customer at XA with some money
--   bob@aurelia.test      governor of XB Borealis

create or replace function pg_temp.add_user(p_id uuid, p_email text) returns void language sql as $$
  insert into auth.users (instance_id, id, aud, role, email, encrypted_password, email_confirmed_at,
                          raw_app_meta_data, raw_user_meta_data, created_at, updated_at,
                          confirmation_token, email_change, email_change_token_new, recovery_token)
  values ('00000000-0000-0000-0000-000000000000', p_id, 'authenticated', 'authenticated', p_email,
          extensions.crypt('sandbox-pass-1', extensions.gen_salt('bf')), now(),
          '{"provider":"email","providers":["email"]}', '{}', now(), now(), '', '', '', '');
  insert into auth.identities (id, user_id, provider_id, identity_data, provider, last_sign_in_at, created_at, updated_at)
  values (gen_random_uuid(), p_id, p_id::text,
          jsonb_build_object('sub', p_id::text, 'email', p_email, 'email_verified', true),
          'email', now(), now(), now());
$$;

-- Act as a signed-in user for the RPC calls below (auth.uid() reads this).
create or replace function pg_temp.act_as(p_id uuid) returns void language sql as $$
  select set_config('request.jwt.claims', json_build_object('sub', p_id, 'role', 'authenticated')::text, false);
$$;

select pg_temp.add_user('00000000-0000-4000-a000-000000000001', 'admin@jex.test');
select pg_temp.add_user('00000000-0000-4000-a000-000000000002', 'governor@aurelia.test');
select pg_temp.add_user('00000000-0000-4000-a000-000000000003', 'alice@aurelia.test');
select pg_temp.add_user('00000000-0000-4000-a000-000000000004', 'bob@aurelia.test');

insert into public.jex_admins (user_id, level) values ('00000000-0000-4000-a000-000000000001', 'director');

insert into public.nations (code, name, membership, is_sandbox) values
  ('XA', 'Aurelia (sandbox)', 'hosted', true),
  ('XB', 'Borealis (sandbox)', 'hosted', true);
insert into public.currencies (code, name, symbol, decimals, nation_id)
select 'AUR', 'Aurel', 'Au', 2, id from public.nations where code = 'XA'
union all
select 'BOR', 'Bor', 'Ƀ', 0, id from public.nations where code = 'XB';

do $$
declare
  v_cust uuid;
  v_alice text;
  v_treasury text;
  v_alice_acct uuid;
begin
  perform pg_temp.act_as('00000000-0000-4000-a000-000000000001');
  perform public.jex_setup_hosted_bank('XA', 'governor@aurelia.test');
  perform public.jex_setup_hosted_bank('XB', 'bob@aurelia.test');

  perform pg_temp.act_as('00000000-0000-4000-a000-000000000004');
  perform public.cb_publish_theme('XB', '{"light": {"ink": "#14202e", "accent": "#9a5b00", "primary": "#1f3a5f", "surface": "#eef2f7", "onPrimary": "#ffffff", "background": "#fbfaf7"}, "layout": "top-nav", "locale": "en-GB", "radius": "square", "density": "comfortable", "tagline": "Steady since the first frost", "bodyFont": "ibm-plex-sans", "displayName": "Royal Bank of Borealis", "headingFont": "source-serif", "currencySymbol": "Ƀ", "symbolPosition": "before"}'::jsonb);

  perform pg_temp.act_as('00000000-0000-4000-a000-000000000003');
  perform public.bank_apply('XA', 'Alice Anders', 'AU-0001');
  select id into v_cust from bank.customers where user_id = '00000000-0000-4000-a000-000000000003';

  perform pg_temp.act_as('00000000-0000-4000-a000-000000000002');
  perform public.cb_customer_decide('XA', v_cust, true, null);
  perform public.cb_money_supply('XA', 'mint', 1000000, 'Starting money for testing');
  select a.number, a.id into v_alice, v_alice_acct from bank.accounts a where a.customer_id = v_cust;
  select a.number into v_treasury from bank.accounts a join public.nations n on n.id = a.nation_id
   where n.code = 'XA' and a.kind = 'treasury';
  perform public.cb_transfer('XA', v_treasury, v_alice, 2500.50, 'Welcome grant for testing');

  perform pg_temp.act_as('00000000-0000-4000-a000-000000000003');
  perform public.bank_send('XA', v_alice_acct, v_treasury, 12.25, 'Tax payment test');

  perform set_config('request.jwt.claims', '', false);
end $$;

-- A country representative with an application waiting for review (sandbox-pass-1).
select pg_temp.add_user('00000000-0000-4000-a000-000000000005', 'rep@nordmark.test');
do $$
begin
  perform pg_temp.act_as('00000000-0000-4000-a000-000000000005');
  perform public.jex_apply('{"contact_name":"Nora Nord","contact_role":"Governor of the Nordmark Central Bank","country_name":"Nordmark","website":"https://nordmark.example","founded":"March 2024","citizens":"240","government":"A constitutional republic with an elected council of seven and a written constitution.","currency_name":"Nordmark krone","currency_code":"NMK","bank_mode":"hosted","vouching_member":"Aurelia","rule_changes":"A longer notice period before leaving."}'::jsonb);
  perform set_config('request.jwt.claims', '', false);
end $$;

-- The test web server's secret (JEX_SERVER_SECRET in .env.localdb.local, written by nas-db.mjs).
insert into public.jex_server_keys (key_hash, label)
values (extensions.digest('jex-test-server-secret-nas-db-only-0123456789', 'sha256'), 'TrueNAS test server');

-- Open jars for the two sandbox currencies so the exchange pages have data. A jar's money has to
-- be in JEX's account at the bank first (exactly the jar's amount), so each governor moves it
-- there. Jars open 1:1 (N units against N CWU). Alice also gets an account at Borealis, so a swap
-- from AUR to BOR can be tried end to end.
do $$
declare v_from text; v_jex text; v_cust uuid;
begin
  perform pg_temp.act_as('00000000-0000-4000-a000-000000000002');
  select number into v_from from bank.accounts a join public.nations n on n.id = a.nation_id where n.code = 'XA' and a.kind = 'treasury';
  select number into v_jex from bank.accounts a join public.nations n on n.id = a.nation_id where n.code = 'XA' and a.kind = 'jex';
  perform public.cb_transfer('XA', v_from, v_jex, 500000, 'Money for the AUR jar on JEX');

  perform pg_temp.act_as('00000000-0000-4000-a000-000000000004');
  perform public.cb_money_supply('XB', 'mint', 3000000, 'Starting money for testing');
  select number into v_from from bank.accounts a join public.nations n on n.id = a.nation_id where n.code = 'XB' and a.kind = 'treasury';
  select number into v_jex from bank.accounts a join public.nations n on n.id = a.nation_id where n.code = 'XB' and a.kind = 'jex';
  perform public.cb_transfer('XB', v_from, v_jex, 100000, 'Money for the BOR jar on JEX');

  perform pg_temp.act_as('00000000-0000-4000-a000-000000000001');
  perform public.jex_admin_open_pool('AUR', 500000, null);   -- 500,000 AUR / 500,000 CWU
  perform public.jex_admin_open_pool('BOR', 100000, null);   -- 100,000 BOR / 100,000 CWU

  perform pg_temp.act_as('00000000-0000-4000-a000-000000000003');
  perform public.bank_apply('XB', 'Alice Anders', 'BO-0001');
  select c.id into v_cust from bank.customers c join public.nations n on n.id = c.nation_id
   where c.user_id = '00000000-0000-4000-a000-000000000003' and n.code = 'XB';
  perform pg_temp.act_as('00000000-0000-4000-a000-000000000004');
  perform public.cb_customer_decide('XB', v_cust, true, null);
  perform set_config('request.jwt.claims', '', false);
end $$;

-- Nordmark is a connected (own bank) test country that hasn't linked its bank yet;
-- rep@nordmark.test represents it, so the "Your country" page and the link test can be tried.
do $$
begin
  perform pg_temp.act_as('00000000-0000-4000-a000-000000000001');
  perform public.jex_admin_add_nation('{"code":"XN","name":"Nordmark (sandbox)","membership":"connected","currency_code":"NMK","currency_name":"Nordmark krone","symbol":"kr","decimals":2,"is_sandbox":true,"rep_email":"rep@nordmark.test"}'::jsonb);
  perform set_config('request.jwt.claims', '', false);
end $$;
