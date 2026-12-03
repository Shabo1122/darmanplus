begin;

alter table public.wallet_top_up_requests
  add column if not exists payment_account_code text;

-- The legacy provider column continues to identify the existing payment pipeline.
-- Account code records the actual destination and determines the country.
alter table public.wallet_top_up_requests
  add constraint wallet_top_up_requests_transfer_account_check
  check (payment_account_code in ('ubl', 'sadapay', 'easypaisa', 'mehr_iran'));
create unique index wallet_top_up_requests_transfer_receipt_unique
  on public.wallet_top_up_requests(user_id, receipt_url)
  where payment_account_code is not null;

create function public.create_transfer_wallet_top_up(
  p_user_id uuid, p_receipt_path text, p_payment_account_code text
) returns public.wallet_top_up_requests
language plpgsql security definer set search_path = public
as $$
declare
  request_row public.wallet_top_up_requests;
begin
  if p_payment_account_code is null or p_payment_account_code not in
      ('ubl', 'sadapay', 'easypaisa', 'mehr_iran') then
    raise exception 'Invalid payment account';
  end if;
  if not exists (select 1 from public.users where uid = p_user_id and role = 'patient') then
    raise exception 'Only patients can request a wallet top-up';
  end if;
  if p_receipt_path is null
      or split_part(p_receipt_path, '/', 1) <> p_user_id::text
      or not exists (select 1 from storage.objects
        where bucket_id = 'wallet-receipts' and name = p_receipt_path
          and owner_id = p_user_id::text) then
    raise exception 'Payment receipt is required';
  end if;

  insert into public.wallet_top_up_requests
    (user_id, provider, amount, amount_minor, currency, payment_method,
     receipt_url, status, submitted_at, payment_account_code)
  values (p_user_id, 'jazzcash', null, null, 'PKR', 'jazzcash_manual',
    p_receipt_path, 'pending', now(), p_payment_account_code)
  on conflict (user_id, receipt_url) where payment_account_code is not null do nothing
  returning * into request_row;

  if not found then
    select * into strict request_row from public.wallet_top_up_requests
      where user_id = p_user_id and receipt_url = p_receipt_path
        and payment_account_code is not null;
    if request_row.payment_account_code <> p_payment_account_code then
      raise exception 'This receipt was already submitted with another payment account';
    end if;
  end if;
  return request_row;
end;
$$;

create function public.admin_decide_manual_top_up(
  p_request_id uuid, p_action text, p_amount numeric, p_reason text, p_admin_email text
) returns uuid
language plpgsql security definer set search_path = public
as $$
declare
  request_row public.wallet_top_up_requests;
  new_balance numeric;
  transaction_id uuid;
  decided_at timestamptz := now();
  details jsonb;
begin
  select * into request_row from public.wallet_top_up_requests
    where id = p_request_id and receipt_url is not null for update;
  if not found then raise sqlstate 'PT404' using message = 'Manual top-up not found'; end if;
  if request_row.status not in ('pending', 'submitted') then
    raise sqlstate 'PT409' using message = 'This request is already processed';
  end if;
  details := coalesce(request_row.response_payload, '{}'::jsonb)
    || jsonb_build_object('manual_admin_email', p_admin_email);

  if p_action = 'reject' then
    update public.wallet_top_up_requests set status = 'failed',
      response_message = coalesce(nullif(p_reason, ''), 'Manual payment rejected by admin'),
      response_payload = details || jsonb_build_object('rejection_reason', nullif(p_reason, '')),
      completed_at = decided_at, updated_at = decided_at where id = p_request_id;
    return request_row.user_id;
  end if;

  if p_action is distinct from 'approve' or p_amount is null or p_amount <= 0
      or p_amount >= 10000000000 or p_amount <> round(p_amount, 2) then
    raise sqlstate 'PT400' using message = 'Enter a valid PKR credit with at most two decimal places';
  end if;
  perform pg_advisory_xact_lock(hashtextextended(request_row.user_id::text || '/' || request_row.receipt_url, 0));
  if exists (select 1 from public.wallet_top_up_requests
    where user_id = request_row.user_id and receipt_url = request_row.receipt_url
      and id <> p_request_id and status in ('succeeded', 'verified')) then
    raise sqlstate 'PT409' using message = 'This receipt has already been credited';
  end if;

  update public.users set wallet_balance = coalesce(wallet_balance, 0) + p_amount,
    updated_at = decided_at where uid = request_row.user_id returning wallet_balance into new_balance;
  if not found then raise sqlstate 'PT404' using message = 'Wallet owner not found'; end if;

  insert into public.wallet_transactions
    (user_id, top_up_request_id, transaction_type, currency, amount, balance_after, description, metadata)
  values (request_row.user_id, request_row.id, 'wallet_top_up', 'PKR', p_amount, new_balance,
    case when request_row.payment_account_code is null then 'JazzCash wallet top-up approved by admin'
      else 'Manual bank transfer approved by admin' end,
    jsonb_build_object('provider', coalesce(request_row.payment_account_code, 'jazzcash'),
      'receipt_url', request_row.receipt_url, 'manual_admin_email', p_admin_email))
  returning id into transaction_id;

  update public.wallet_top_up_requests set amount = p_amount, amount_minor = round(p_amount * 100),
    status = 'succeeded', response_code = 'MANUAL_APPROVED',
    response_message = 'Manual payment approved by admin', response_payload = details,
    wallet_transaction_id = transaction_id, completed_at = decided_at, updated_at = decided_at
    where id = p_request_id;
  return request_row.user_id;
end;
$$;

revoke all on function public.create_transfer_wallet_top_up(uuid,text,text) from public, anon, authenticated;
revoke all on function public.admin_decide_manual_top_up(uuid,text,numeric,text,text) from public, anon, authenticated;
grant execute on function public.create_transfer_wallet_top_up(uuid,text,text) to service_role;
grant execute on function public.admin_decide_manual_top_up(uuid,text,numeric,text,text) to service_role;

commit;
