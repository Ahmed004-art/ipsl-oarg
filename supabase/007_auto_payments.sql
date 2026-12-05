-- =====================================================================
--  007: Fully automatic payment settlement (no manual verification)
-- =====================================================================
alter type pay_status add value if not exists 'expired';
alter type pay_status add value if not exists 'cancelled';

alter table payments
  add column if not exists expires_at     timestamptz,
  add column if not exists failure_reason text,
  add column if not exists last_checked_at timestamptz;

-- Staff can no longer change payment status by hand: settlement comes only
-- from Monime (webhook / scheduled sync running with the service role).
drop policy if exists "pay staff" on payments;

-- Notify the applicant about every final outcome.
create or replace function public.payment_verified() returns trigger
language plpgsql security definer set search_path = public as $$
declare t text; b text;
begin
  if new.status is not distinct from old.status then return new; end if;
  if new.status = 'verified' then
    t := 'Payment confirmed – ' || new.transaction_ref;
    b := 'We received SLE ' || new.amount_sle || ' via Monime. Thank you.';
  elsif new.status in ('failed','expired','cancelled') then
    t := 'Payment ' || new.status::text || ' – ' || new.transaction_ref;
    b := coalesce(new.failure_reason, 'The payment was not completed.') || ' No money was taken. You can start a new payment at any time.';
  else
    return new;
  end if;
  insert into notifications(user_id, title, body, link)
  values (new.payer_id, t, b, '/applications/' || new.application_id);
  return new;
end $$;

-- Scheduled sync every minute (pg_cron + pg_net call the monime-sync Edge Function).
create extension if not exists pg_cron;
create extension if not exists pg_net;
