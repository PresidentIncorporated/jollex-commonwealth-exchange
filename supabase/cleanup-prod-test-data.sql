-- One-off: remove the sandbox countries (XA Aurelia, XB Borealis) and the test logins
-- from the PRODUCTION JEX database. Test data now lives only in the TrueNAS test DB.
-- Run once in Supabase → SQL Editor for project mcleyukmrgezwgrjyfqf. It runs as one
-- transaction: the append-only guards are switched off and back on inside it.
begin;
alter table bank.transfers disable trigger transfers_append_only;
alter table bank.actions disable trigger actions_append_only;
alter table bank.accounts disable trigger bank_accounts_no_delete;
alter table public.nation_branding_history disable trigger nation_branding_history_append_only;

delete from bank.transfers where nation_id in (select id from public.nations where is_sandbox);
delete from bank.actions where nation_id in (select id from public.nations where is_sandbox);
delete from bank.accounts where nation_id in (select id from public.nations where is_sandbox);
delete from bank.customers where nation_id in (select id from public.nations where is_sandbox);
delete from bank.staff where nation_id in (select id from public.nations where is_sandbox);
delete from public.nation_branding_history where nation_id in (select id from public.nations where is_sandbox);
delete from public.nation_branding where nation_id in (select id from public.nations where is_sandbox);
delete from public.currencies where nation_id in (select id from public.nations where is_sandbox);
delete from public.nations where is_sandbox;
delete from auth.users where email like '%@aurelia.test' or email = 'jpdinh@jollaria.org';

alter table bank.transfers enable trigger transfers_append_only;
alter table bank.actions enable trigger actions_append_only;
alter table bank.accounts enable trigger bank_accounts_no_delete;
alter table public.nation_branding_history enable trigger nation_branding_history_append_only;
commit;

-- Should show 0 users, 0 nations, 0 bank accounts:
select (select count(*) from auth.users) users, (select count(*) from public.nations) nations,
       (select count(*) from bank.accounts) bank_accounts;
