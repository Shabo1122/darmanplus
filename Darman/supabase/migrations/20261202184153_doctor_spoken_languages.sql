create table if not exists public.doctor_spoken_language_preferences (
  doctor_id uuid primary key references public.users(uid) on delete cascade,
  language_codes text[] not null,
  source text not null default 'doctor_selected',
  constraint doctor_spoken_language_source
    check (source in ('doctor_selected', 'initial_default')),
  constraint doctor_spoken_language_codes
    check (
      array_ndims(language_codes) = 1
      and cardinality(language_codes) between 1 and 4
      and array_position(language_codes, null) is null
      and language_codes <@ array['en','ur','bal','fa']::text[]
      and cardinality(language_codes) =
        ('en' = any(language_codes))::int + ('ur' = any(language_codes))::int +
        ('bal' = any(language_codes))::int + ('fa' = any(language_codes))::int
    )
);

alter table public.doctor_spoken_language_preferences enable row level security;
revoke all on public.doctor_spoken_language_preferences from public, anon, authenticated;
grant select, insert, update on public.doctor_spoken_language_preferences to authenticated;
grant select, insert on public.doctor_spoken_language_preferences to service_role;

drop policy if exists doctor_owns_spoken_languages_read on public.doctor_spoken_language_preferences;
create policy doctor_owns_spoken_languages_read
on public.doctor_spoken_language_preferences for select to authenticated
using (
  doctor_id = (select auth.uid()) and exists (
    select 1 from public.users u where u.uid = doctor_id and u.role = 'doctor'
  )
);

drop policy if exists doctor_owns_spoken_languages_insert on public.doctor_spoken_language_preferences;
create policy doctor_owns_spoken_languages_insert
on public.doctor_spoken_language_preferences for insert to authenticated
with check (
  doctor_id = (select auth.uid()) and source = 'doctor_selected' and exists (
    select 1 from public.users u where u.uid = doctor_id and u.role = 'doctor'
  )
);

drop policy if exists doctor_owns_spoken_languages_update on public.doctor_spoken_language_preferences;
create policy doctor_owns_spoken_languages_update
on public.doctor_spoken_language_preferences for update to authenticated
using (
  doctor_id = (select auth.uid()) and exists (
    select 1 from public.users u where u.uid = doctor_id and u.role = 'doctor'
  )
)
with check (
  doctor_id = (select auth.uid()) and source = 'doctor_selected' and exists (
    select 1 from public.users u where u.uid = doctor_id and u.role = 'doctor'
  )
);
