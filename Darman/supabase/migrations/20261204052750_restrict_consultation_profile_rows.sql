-- Cutover only after the replacement clients are available and the legacy
-- booking impact has been approved. Keep this separate from document privacy.
begin;

drop policy "Doctors are publicly viewable" on public.users;
drop policy "Doctors can view patients they have bookings with" on public.users;

create policy "Authenticated clients can select only their own profile"
on public.users as restrictive
for select to authenticated
using ((select auth.uid()) = uid);

commit;
