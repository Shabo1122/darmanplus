-- Deploy the signed-link readers in admin and mobile before making this bucket private.
-- Existing document objects and stored relative paths are retained.
begin;

update storage.buckets
set public = false
where id = 'doctor-documents';

create policy "Doctor verification document owner can read"
on storage.objects
for select
to authenticated
using (
  bucket_id = 'doctor-documents'
  and (storage.foldername(name))[1] = (select auth.uid())::text
);

commit;
