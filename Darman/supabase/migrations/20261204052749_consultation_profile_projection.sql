begin;

create schema if not exists darman_private;
revoke all on schema darman_private from public, anon, authenticated;
grant usage on schema darman_private to authenticated;

-- The caller must be the other party in an existing booking. Profile owners
-- continue to read their own full record through the existing users policy.
create function darman_private.consultation_profiles(p_user_ids uuid[])
returns table (
  uid uuid, name text, name_fa text, role text, profile_image text,
  title text, specialization text, is_doctor_verified boolean
)
language sql stable security definer
set search_path = ''
as $$
  with caller as (select auth.uid() as uid)
  select u.uid, u.name, u.name_fa, u.role, u.profile_image,
    u.title, u.specialization, u.is_doctor_verified
  from public.users u, caller
  where caller.uid is not null
    and cardinality(p_user_ids) between 1 and 100
    and u.uid = any(p_user_ids)
    and (
      exists (select 1 from public.bookings b
        where b.patient_id = caller.uid and b.doctor_id = u.uid)
      or exists (select 1 from public.bookings b
        where b.doctor_id = caller.uid and b.patient_id = u.uid)
    );
$$;

revoke all on function darman_private.consultation_profiles(uuid[])
from public, anon, authenticated;
grant execute on function darman_private.consultation_profiles(uuid[]) to authenticated;

create function public.consultation_profiles(p_user_ids uuid[])
returns table (
  uid uuid, name text, name_fa text, role text, profile_image text,
  title text, specialization text, is_doctor_verified boolean
)
language sql stable security invoker
set search_path = ''
as $$
  select * from darman_private.consultation_profiles(p_user_ids);
$$;

revoke all on function public.consultation_profiles(uuid[])
from public, anon, authenticated;
grant execute on function public.consultation_profiles(uuid[]) to authenticated;

commit;
