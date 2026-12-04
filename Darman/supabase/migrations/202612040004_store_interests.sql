alter table public.medicines_delivery_interest
  add column store_categories text[],
  add column store_city text,
  add column store_consented_at timestamptz,
  add column store_withdrawn_at timestamptz,
  add column display_city text generated always as (coalesce(store_city, city)) stored,
  add column display_categories text[] generated always as (coalesce(store_categories, needs)) stored;

-- Existing clients still write their original four codes and city.
alter table public.medicines_delivery_interest
  drop constraint medicines_delivery_interest_needs_check,
  add constraint medicines_delivery_interest_legacy_needs_check check (
    (cardinality(needs) between 1 and 4 or (needs = '{}' and store_categories is not null))
    and array_position(needs, null) is null
    and needs <@ array['prescription', 'everyday', 'cosmetics', 'personal_care']
  ),
  add constraint medicines_delivery_interest_store_fields_check check (
    (store_categories is null and store_city is null and store_consented_at is null
      and store_withdrawn_at is null)
    or (store_categories is not null and store_city is not null and store_consented_at is not null
      and char_length(store_city) between 1 and 80 and store_city = btrim(store_city)
      and cardinality(store_categories) between 1 and 6
      and array_position(store_categories, null) is null
      and store_categories <@ array['skincare', 'makeup', 'haircare', 'medicines', 'personal_care', 'mother_and_baby'])
  );

create function public.save_store_interest(p_city text, p_categories text[])
returns void
language plpgsql security definer set search_path = ''
as $$
declare
  owner_id uuid := auth.uid();
  area text := btrim(p_city);
  categories text[];
begin
  if owner_id is null or not exists (
    select 1 from public.users where uid = owner_id and role = 'patient'
  ) then
    raise exception 'A patient account is required' using errcode = '42501';
  end if;
  if area is null or length(area) not between 1 and 80 or p_categories is null
    or cardinality(p_categories) not between 1 and 6
    or array_position(p_categories, null) is not null
    or not p_categories <@ array['skincare', 'makeup', 'haircare', 'medicines', 'personal_care', 'mother_and_baby']
  then
    raise exception 'Enter a city and select valid Store categories' using errcode = '22023';
  end if;
  select array_agg(distinct category order by category) into categories
  from unnest(p_categories) as category;
  insert into public.medicines_delivery_interest as existing
    (patient_id, city, needs, store_city, store_categories, store_consented_at)
  values (owner_id, area, '{}', area, categories, now())
  on conflict (patient_id) do update set
    store_city = excluded.store_city,
    store_categories = excluded.store_categories,
    store_consented_at = case when existing.store_withdrawn_at is null
      then coalesce(existing.store_consented_at, excluded.store_consented_at)
      else excluded.store_consented_at end,
    store_withdrawn_at = null;
end;
$$;

create function public.withdraw_store_interest()
returns void
language plpgsql security definer set search_path = ''
as $$
declare
  owner_id uuid := auth.uid();
begin
  if owner_id is null or not exists (
    select 1 from public.users where uid = owner_id and role = 'patient'
  ) then
    raise exception 'A patient account is required' using errcode = '42501';
  end if;
  update public.medicines_delivery_interest
    set store_withdrawn_at = now()
    where patient_id = owner_id and store_consented_at is not null
      and store_withdrawn_at is null;
end;
$$;

revoke all on function public.save_store_interest(text, text[]),
  public.withdraw_store_interest() from public, anon, authenticated, service_role;
grant execute on function public.save_store_interest(text, text[]),
  public.withdraw_store_interest() to authenticated;

create function public.store_interest_summary()
returns jsonb
language sql stable set search_path = ''
as $$
  with active as (
    select display_city, store_categories, store_consented_at
    from public.medicines_delivery_interest
    where store_consented_at is not null and store_withdrawn_at is null
  ),
  category_totals as (
    select category, count(*) as total from active
    cross join lateral unnest(store_categories) as category group by category
  ),
  city_totals as (
    select display_city as city, count(*) as total from active
    group by display_city order by total desc, city limit 8
  )
  select jsonb_build_object(
    'active', (select count(*) from active),
    'recent', (select count(*) from active where store_consented_at >= now() - interval '7 days'),
    'categories', coalesce((select jsonb_object_agg(category,total) from category_totals), '{}'::jsonb),
    'cities', coalesce((select jsonb_agg(to_jsonb(city_totals) order by total desc, city) from city_totals), '[]'::jsonb)
  );
$$;

revoke all on function public.store_interest_summary() from public, anon, authenticated, service_role;
grant execute on function public.store_interest_summary() to service_role;
