-- =====================================================================
--  003: Gazette & oppositions, renewals, support desk
-- =====================================================================

-- ---------- publication date + opposition window ----------
alter table applications add column if not exists published_at timestamptz;

create or replace function public.app_published_at() returns trigger language plpgsql as $$
begin
  if new.status = 'published' and new.published_at is null then new.published_at := now(); end if;
  return new;
end $$;
drop trigger if exists trg_app_published on applications;
create trigger trg_app_published before update of status on applications
  for each row execute function app_published_at();

-- public gazette: published applications open for opposition (60 days)
create or replace view public_gazette with (security_invoker = false) as
  select a.id, a.reference_no, a.ip_type, a.title, a.description, a.published_at,
         (a.published_at + interval '60 days') as opposition_deadline,
         p.full_name as applicant_name, p.organization,
         t.mark_text, t.nice_classes, t.goods_services
  from applications a
  join profiles p on p.id = a.applicant_id
  left join trademarks t on t.application_id = a.id
  where a.status = 'published';
grant select on public_gazette to anon, authenticated;

-- ---------- OPPOSITIONS ----------
do $$ begin create type opposition_status as enum ('pending','upheld','dismissed','withdrawn');
exception when duplicate_object then null; end $$;

create table if not exists oppositions (
  id             uuid primary key default uuid_generate_v4(),
  application_id uuid not null references applications(id) on delete cascade,
  opponent_id    uuid not null references profiles(id),
  grounds        text not null,          -- e.g. prior rights, confusing similarity, bad faith
  statement      text not null,
  earlier_right  text,                    -- earlier mark / reg no.
  status         opposition_status not null default 'pending',
  decision_note  text,
  decided_by     uuid references profiles(id),
  created_at     timestamptz not null default now(),
  decided_at     timestamptz
);
alter table oppositions enable row level security;

create policy "opp insert during window" on oppositions for insert to authenticated with check (
  opponent_id = auth.uid() and exists (
    select 1 from applications a where a.id = application_id and a.status = 'published'
      and a.applicant_id <> auth.uid() and now() <= a.published_at + interval '60 days'));
create policy "opp read" on oppositions for select using (
  opponent_id = auth.uid() or is_staff()
  or exists (select 1 from applications a where a.id = application_id and a.applicant_id = auth.uid()));
create policy "opp staff" on oppositions for update using (is_staff());
create policy "opp withdraw" on oppositions for update using (opponent_id = auth.uid() and status = 'pending')
  with check (status = 'withdrawn');

create or replace function public.opposition_notify() returns trigger
language plpgsql security definer set search_path = public as $$
declare app record;
begin
  select id, title, applicant_id into app from applications where id = new.application_id;
  if tg_op = 'INSERT' then
    insert into notifications(user_id, title, body, link) values
      (app.applicant_id, 'Opposition filed – ' || app.title,
       'A third party has opposed your application. You may respond via the help desk or examiner remarks.',
       '/applications/' || app.id);
  elsif new.status <> old.status and new.status in ('upheld','dismissed') then
    insert into notifications(user_id, title, body, link) values
      (new.opponent_id, 'Opposition ' || new.status || ' – ' || app.title, coalesce(new.decision_note,''), '/gazette'),
      (app.applicant_id, 'Opposition ' || new.status || ' – ' || app.title, coalesce(new.decision_note,''), '/applications/' || app.id);
  end if;
  return new;
end $$;
drop trigger if exists trg_opp_notify on oppositions;
create trigger trg_opp_notify after insert or update of status on oppositions for each row execute function opposition_notify();
create trigger audit_oppositions after insert or update on oppositions for each row execute function audit();

-- ---------- RENEWALS ----------
alter table payments add column if not exists purpose text not null default 'filing'
  check (purpose in ('filing','renewal'));

insert into fee_schedule(ip_type, item, amount_sle) values
 ('trademark','Renewal',1), ('industrial_design','Renewal',1), ('business_name','Renewal',1), ('patent','Annual maintenance',1)
on conflict (ip_type, item) do nothing;

-- a verified renewal payment extends protection automatically
create or replace function public.apply_renewal() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if new.purpose = 'renewal' and new.status = 'verified' and old.status is distinct from 'verified' then
    update applications set expires_at = (greatest(coalesce(expires_at, now()::date), now()::date) + case ip_type
        when 'trademark' then interval '10 years' when 'industrial_design' then interval '5 years'
        when 'business_name' then interval '1 year' when 'patent' then interval '1 year' else interval '0' end)::date
    where id = new.application_id;
    insert into notifications(user_id, title, body, link)
    select applicant_id, 'Renewal confirmed – ' || title, 'Protection extended to ' || to_char(expires_at,'DD Mon YYYY'), '/applications/' || id
    from applications where id = new.application_id;
  end if;
  return new;
end $$;
drop trigger if exists trg_apply_renewal on payments;
create trigger trg_apply_renewal after update of status on payments for each row execute function apply_renewal();

-- ---------- SUPPORT DESK ----------
do $$ begin create type ticket_status as enum ('open','answered','closed');
exception when duplicate_object then null; end $$;

create table if not exists support_tickets (
  id          uuid primary key default uuid_generate_v4(),
  ticket_no   text unique,
  user_id     uuid not null references profiles(id) on delete cascade,
  subject     text not null,
  category    text not null,            -- application, payment, technical, legal
  application_id uuid references applications(id) on delete set null,
  status      ticket_status not null default 'open',
  created_at  timestamptz not null default now(),
  updated_at  timestamptz not null default now()
);
create sequence if not exists ticket_seq start 1001;
create table if not exists ticket_messages (
  id          bigserial primary key,
  ticket_id   uuid not null references support_tickets(id) on delete cascade,
  author_id   uuid not null references profiles(id),
  body        text not null,
  created_at  timestamptz not null default now()
);
alter table support_tickets enable row level security;
alter table ticket_messages enable row level security;

create policy "ticket own/staff read" on support_tickets for select using (user_id = auth.uid() or is_staff());
create policy "ticket create"  on support_tickets for insert with check (user_id = auth.uid());
create policy "ticket update"  on support_tickets for update using (user_id = auth.uid() or is_staff());
create policy "msg read" on ticket_messages for select using (exists (select 1 from support_tickets t where t.id = ticket_id and (t.user_id = auth.uid() or is_staff())));
create policy "msg write" on ticket_messages for insert with check (author_id = auth.uid()
  and exists (select 1 from support_tickets t where t.id = ticket_id and (t.user_id = auth.uid() or is_staff())));

create or replace function public.ticket_defaults() returns trigger language plpgsql as $$
begin
  new.ticket_no := 'HD-' || to_char(now(),'YYMM') || '-' || nextval('ticket_seq');
  return new;
end $$;
drop trigger if exists trg_ticket_no on support_tickets;
create trigger trg_ticket_no before insert on support_tickets for each row execute function ticket_defaults();

create or replace function public.ticket_message_notify() returns trigger
language plpgsql security definer set search_path = public as $$
declare t record; staff boolean;
begin
  select * into t from support_tickets where id = new.ticket_id;
  staff := (select role in ('examiner','admin') from profiles where id = new.author_id);
  update support_tickets set updated_at = now(),
    status = case when staff then 'answered'::ticket_status else 'open'::ticket_status end where id = t.id;
  if staff then
    insert into notifications(user_id, title, body, link)
    values (t.user_id, 'Reply on ' || t.ticket_no, left(new.body, 140), '/support');
  end if;
  return new;
end $$;
drop trigger if exists trg_ticket_msg on ticket_messages;
create trigger trg_ticket_msg after insert on ticket_messages for each row execute function ticket_message_notify();

alter publication supabase_realtime add table ticket_messages, support_tickets;
