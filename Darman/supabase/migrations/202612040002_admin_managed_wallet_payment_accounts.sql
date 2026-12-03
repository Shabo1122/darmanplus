begin;

create table public.wallet_payment_accounts (
  code text primary key check (code in ('ubl', 'sadapay', 'easypaisa', 'mehr_iran')),
  holder text not null default '' check (char_length(holder) <= 120),
  holder_fa text not null default '' check (char_length(holder_fa) <= 120),
  iban text not null default '',
  account_number text not null default '',
  card_number text not null default '',
  sheba text not null default '',
  logo_path text check (left(logo_path, length(code) + 1) = code || '/'),
  enabled boolean not null default false,
  updated_at timestamptz not null default now(),
  check (iban = '' or (code = 'ubl' and iban ~ '^PK[0-9]{2}UNIL[0-9A-Z]{16}$')),
  check (account_number = '' or
    (code in ('sadapay', 'easypaisa') and account_number ~ '^03[0-9]{9}$') or
    (code = 'mehr_iran' and account_number ~ '^[0-9]{5,26}$')),
  check (card_number = '' or (code = 'mehr_iran' and card_number ~ '^[0-9]{16}$')),
  check (sheba = '' or (code = 'mehr_iran' and sheba ~ '^IR[0-9]{24}$')),
  constraint wallet_payment_accounts_ready check (not enabled or (
    btrim(holder) <> '' and case code
      when 'ubl' then iban <> ''
      when 'mehr_iran' then btrim(holder_fa) <> '' and account_number <> ''
        and card_number <> '' and sheba <> ''
      else account_number <> ''
    end
  ))
);

alter table public.wallet_payment_accounts enable row level security;
revoke all on public.wallet_payment_accounts from public, anon, authenticated;
grant select, update on public.wallet_payment_accounts to service_role;

insert into public.wallet_payment_accounts(code)
values ('ubl'), ('sadapay'), ('easypaisa'), ('mehr_iran');

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('wallet-payment-logos', 'wallet-payment-logos', false, 1048576,
  array['image/jpeg', 'image/png', 'image/webp']);

commit;
