create table public.medicines_delivery_interest (
  patient_id uuid primary key references public.users(uid) on delete cascade,
  city text not null check (city = btrim(city) and char_length(city) between 1 and 80),
  needs text[] not null check (
    cardinality(needs) between 1 and 4
    and array_position(needs, null) is null
    and needs <@ array['prescription', 'everyday', 'cosmetics', 'personal_care']::text[]
  ),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index medicines_delivery_interest_recent_idx
  on public.medicines_delivery_interest (updated_at desc, patient_id);

alter table public.medicines_delivery_interest enable row level security;
revoke all on public.medicines_delivery_interest from public, anon, authenticated, service_role;
grant select on public.medicines_delivery_interest to authenticated, service_role;
grant insert (patient_id, city, needs), update (patient_id, city, needs)
  on public.medicines_delivery_interest to authenticated;

create policy patient_owns_medicines_delivery_interest
on public.medicines_delivery_interest for all to authenticated
using (
  patient_id = (select auth.uid()) and exists (
    select 1 from public.users u where u.uid = patient_id and u.role = 'patient'
  )
)
with check (
  patient_id = (select auth.uid()) and exists (
    select 1 from public.users u where u.uid = patient_id and u.role = 'patient'
  )
);

create function public.set_medicines_delivery_interest_updated_at()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  new.updated_at := now();
  return new;
end;
$$;

revoke all on function public.set_medicines_delivery_interest_updated_at() from public, anon, authenticated;

create trigger medicines_delivery_interest_updated_at
before update on public.medicines_delivery_interest
for each row execute function public.set_medicines_delivery_interest_updated_at();
