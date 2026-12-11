-- Nation branding for hosted banks: colours, fonts, shape, layout, logo, wording.
--
-- The theme is JSON matching `NationTheme` in packages/core/src/theme.ts. The app
-- validates it (allowed fonts, readable contrast, no markup) before saving, and turns
-- it into CSS variables. Nations never supply raw CSS, HTML or scripts.
--
-- Changes are kept: `nation_branding_history` stores every published version so a
-- central bank can roll back, and so JEX can see who changed what.

create table public.nation_branding (
  nation_id      uuid primary key references public.nations(id),
  theme          jsonb not null,
  draft_theme    jsonb,
  custom_domain  text unique check (custom_domain ~ '^[a-z0-9.-]+\.[a-z]{2,}$'),
  domain_verified_at timestamptz,
  version        integer not null default 1,
  updated_at     timestamptz not null default now(),
  updated_by     uuid,
  check (jsonb_typeof(theme) = 'object' and theme ? 'light' and theme ? 'displayName'),
  check (draft_theme is null or jsonb_typeof(draft_theme) = 'object')
);

create table public.nation_branding_history (
  id         bigint generated always as identity primary key,
  nation_id  uuid not null references public.nations(id),
  version    integer not null,
  theme      jsonb not null,
  published_at timestamptz not null default now(),
  published_by uuid,
  unique (nation_id, version)
);

create function public._branding_history() returns trigger
language plpgsql as $$
begin
  if tg_op = 'INSERT' or new.theme is distinct from old.theme then
    if tg_op = 'UPDATE' then
      new.version := old.version + 1;
    end if;
    new.updated_at := now();
    insert into public.nation_branding_history (nation_id, version, theme, published_by)
    values (new.nation_id, new.version, new.theme, new.updated_by);
  end if;
  return new;
end $$;

create trigger nation_branding_history_trg before insert or update on public.nation_branding
  for each row execute function public._branding_history();

create trigger nation_branding_history_append_only before update or delete on public.nation_branding_history
  for each row execute function public._no_change();

alter table public.nation_branding enable row level security;
alter table public.nation_branding_history enable row level security;
