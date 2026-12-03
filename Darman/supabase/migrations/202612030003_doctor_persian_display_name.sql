begin;

alter table public.users
  add column if not exists name_fa text;

comment on column public.users.name_fa is
  'Optional doctor-authored Persian display name. Existing names remain canonical.';

commit;
