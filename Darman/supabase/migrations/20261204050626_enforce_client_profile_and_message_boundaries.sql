begin;

-- Keep patient/doctor signup and doctor resubmission working while
-- reserving verification and suspension changes for the trusted backend.
create function public.protect_client_profile_privileges()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if current_user not in ('anon', 'authenticated') then
    return new;
  end if;

  if tg_op = 'INSERT' then
    if new.role is null or new.role not in ('patient', 'doctor')
        or new.is_doctor_verified is true or new.is_admin_suspended is true then
      raise exception 'Restricted profile fields' using errcode = '42501';
    end if;
  elsif new.role is distinct from old.role
      or new.is_admin_suspended is distinct from old.is_admin_suspended
      or (new.is_doctor_verified is true and old.is_doctor_verified is not true) then
    raise exception 'Restricted profile fields' using errcode = '42501';
  end if;

  return new;
end;
$$;

revoke all on function public.protect_client_profile_privileges()
from public, anon, authenticated;

create trigger protect_client_profile_privileges
before insert or update of role, is_doctor_verified, is_admin_suspended
on public.users
for each row execute function public.protect_client_profile_privileges();

-- Restrictive policies are enforced alongside every existing permissive
-- insert policy. Trusted server-side system events continue through their RPCs.
create policy "Client messages must match their consultation room"
on public.chat_messages as restrictive
for insert
to authenticated
with check (
  sender_id = (select auth.uid())
  and type <> 'system'
  and exists (
    select 1 from public.chat_rooms room
    where room.id = chat_messages.chat_room_id
      and room.booking_id = chat_messages.booking_id
      and (room.patient_id = (select auth.uid()) or room.doctor_id = (select auth.uid()))
  )
);


-- Preserve the shipped client's direct doctor-accept call. Other booking
-- changes, including creation, cancellation and settlement, use server RPCs.
revoke insert, update, delete on public.bookings from public, anon, authenticated;
grant update (status, accepted_at, started_at, session_start_status,
  session_start_responded_at, updated_at) on public.bookings to authenticated;

create function public.guard_legacy_doctor_booking_acceptance()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if current_user not in ('anon', 'authenticated') then
    return new;
  end if;
  if (select auth.uid()) is distinct from old.doctor_id
      or old.status is distinct from 'pending'
      or new.status is null
      or new.status not in ('accepted', 'inProgress') then
    raise exception 'This consultation cannot be accepted by this account'
      using errcode = '42501';
  end if;
  new.status := 'inProgress';
  new.accepted_at := now();
  new.started_at := new.accepted_at;
  new.session_start_status := 'none';
  new.session_start_responded_at := new.accepted_at;
  new.updated_at := new.accepted_at;
  return new;
end;
$$;

revoke all on function public.guard_legacy_doctor_booking_acceptance()
from public, anon, authenticated;

create trigger guard_legacy_doctor_booking_acceptance
before update on public.bookings
for each row execute function public.guard_legacy_doctor_booking_acceptance();

commit;
