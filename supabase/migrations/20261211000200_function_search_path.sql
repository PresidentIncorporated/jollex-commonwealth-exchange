-- Pin search_path on every function (Supabase advisor 0011). The bodies already use
-- fully qualified public.* names, so an empty search_path changes nothing else.
alter function public._apply_posting() set search_path = '';
alter function public._check_journal_balanced() set search_path = '';
alter function public._no_change() set search_path = '';
alter function public._guard_account_update() set search_path = '';
alter function public.pool_withdrawable_cwu(uuid) set search_path = '';
alter function public._no_second_genesis() set search_path = '';
alter function public._branding_history() set search_path = '';
