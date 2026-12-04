-- =====================================================================
--  002: Live payments via Monime (run AFTER schema.sql)
-- =====================================================================
alter type pay_method add value if not exists 'monime';

alter table payments
  add column if not exists provider            text default 'manual',
  add column if not exists provider_session_id text unique,
  add column if not exists checkout_url        text,
  add column if not exists official_fee_sle    numeric(12,2),   -- fee per schedule (amount_sle = what was actually charged)
  add column if not exists completed_at        timestamptz;

-- processed webhook events (idempotency / replay protection)
create table if not exists webhook_events (
  id          text primary key,          -- Monime event.id
  name        text not null,
  payload     jsonb not null,
  received_at timestamptz not null default now()
);
alter table webhook_events enable row level security;   -- service role only

-- notify applicant when a payment is verified
create or replace function public.payment_verified() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if new.status = 'verified' and old.status is distinct from 'verified' then
    insert into notifications(user_id, title, body, link)
    values (new.payer_id, 'Payment confirmed – ' || new.transaction_ref,
            'We received SLE ' || new.amount_sle || '. Thank you.',
            '/applications/' || new.application_id);
  end if;
  return new;
end $$;
drop trigger if exists trg_payment_verified on payments;
create trigger trg_payment_verified after update of status on payments
  for each row execute function payment_verified();

alter publication supabase_realtime add table payments;
