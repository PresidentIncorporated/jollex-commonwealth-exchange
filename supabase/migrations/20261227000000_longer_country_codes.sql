-- Country codes can be 2 to 5 letters (they were exactly 2). Existing codes stay valid.
alter table public.nations
  drop constraint nations_code_check,
  add constraint nations_code_check check (code ~ '^[A-Z]{2,5}$');

-- Same rule in the "add a country" form's function; the rest of its body stays as it is.
do $$
declare
  v_def text := pg_get_functiondef('public.jex_admin_add_nation(jsonb)'::regprocedure);
  v_new text;
begin
  v_new := replace(replace(v_def, '^[A-Z]{2}$', '^[A-Z]{2,5}$'),
                   'the country code must be 2 letters', 'the country code must be 2 to 5 letters');
  if v_new = v_def then raise exception 'jex_admin_add_nation has changed'; end if;
  execute v_new;
end $$;
