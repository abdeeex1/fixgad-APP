create unique index if not exists wallet_topup_transaction_unique_reference
  on public.wallet_transactions(reference)
  where type = 'topup' and reference is not null;

