-- One-time default for the existing, verified public catalogue at cutover.
-- Preserve any languages the doctor has already selected.
insert into public.doctor_spoken_language_preferences
  (doctor_id, language_codes, source)
select u.uid, array['en', 'ur', 'bal']::text[], 'initial_default'
from public.users as u
where u.role = 'doctor'
  and u.is_doctor_verified is true
  and u.is_profile_completed is true
  and u.created_at < timestamptz '2026-12-03 07:55:00+00'
  and u.uid <> '9b9dd1ed-c6a2-459a-9035-a209f350c0b8'::uuid
  and not exists (
    select 1 from public.doctor_catalogue_audience as audience
    where audience.doctor_id = u.uid
  )
on conflict (doctor_id) do nothing;
