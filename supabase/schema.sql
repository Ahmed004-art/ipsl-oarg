-- =====================================================================
--  IP-SL : Digital Public Goods Legal Compliance & IP Registration System
--  Office of the Administrator and Registrar General (OARG), Sierra Leone
--  Supabase / PostgreSQL schema  (normalised to 3NF)
--  Run in Supabase SQL Editor once, top to bottom.
-- =====================================================================
create extension if not exists pg_trgm;
create extension if not exists "uuid-ossp";

-- ---------- ENUMS ----------
create type user_role   as enum ('applicant','examiner','admin');
create type ip_type     as enum ('copyright','trademark','patent','industrial_design','software','business_name');
create type app_status  as enum ('draft','submitted','under_examination','info_requested','published','registered','rejected','withdrawn');
create type pay_status  as enum ('pending','verified','failed','refunded');
create type pay_method  as enum ('orange_money','afrimoney','bank_transfer','card');
create type party_role  as enum ('author','owner','inventor','designer','developer','proprietor');

-- ---------- USERS (profiles extend auth.users) ----------
create table profiles (
  id            uuid primary key references auth.users(id) on delete cascade,
  full_name     text not null,
  email         text not null,
  phone         text,
  national_id   text,
  organization  text,
  address       text,
  district      text,
  role          user_role not null default 'applicant',
  avatar_url    text,
  is_active     boolean not null default true,
  created_at    timestamptz not null default now()
);

-- helper role checks (security definer avoids RLS recursion)
create or replace function public.my_role() returns user_role
language sql stable security definer set search_path = public as
$$ select role from profiles where id = auth.uid() $$;

create or replace function public.is_staff() returns boolean
language sql stable security definer set search_path = public as
$$ select coalesce((select role in ('examiner','admin') from profiles where id = auth.uid()), false) $$;

-- auto-create profile on signup
create or replace function public.handle_new_user() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  insert into profiles(id, full_name, email, phone, organization)
  values (new.id,
          coalesce(new.raw_user_meta_data->>'full_name', split_part(new.email,'@',1)),
          new.email,
          new.raw_user_meta_data->>'phone',
          new.raw_user_meta_data->>'organization');
  return new;
end $$;
create trigger on_auth_user_created after insert on auth.users
  for each row execute function public.handle_new_user();

-- ---------- FEE SCHEDULE ----------
create table fee_schedule (
  id          serial primary key,
  ip_type     ip_type not null,
  item        text not null,             -- e.g. 'Filing fee', 'Registration fee'
  amount_sle  numeric(12,2) not null,    -- Leones (SLE)
  unique (ip_type, item)
);

-- ---------- APPLICATIONS (common header) ----------
create sequence app_seq start 1001;
create table applications (
  id                uuid primary key default uuid_generate_v4(),
  reference_no      text unique,                         -- OARG/TM/2026/001001
  applicant_id      uuid not null references profiles(id) on delete restrict,
  ip_type           ip_type not null,
  title             text not null,
  description       text,
  status            app_status not null default 'draft',
  examiner_id       uuid references profiles(id),
  registration_no   text unique,
  submitted_at      timestamptz,
  decided_at        timestamptz,
  expires_at        date,
  created_at        timestamptz not null default now(),
  updated_at        timestamptz not null default now()
);
create index on applications(applicant_id);
create index on applications(status);
create index applications_title_trgm on applications using gin (title gin_trgm_ops);

-- parties (authors / inventors / owners...) -> removes repeating groups (1NF/3NF)
create table application_parties (
  id              serial primary key,
  application_id  uuid not null references applications(id) on delete cascade,
  role            party_role not null,
  full_name       text not null,
  nationality     text default 'Sierra Leonean',
  address         text
);

-- ---------- TYPE-SPECIFIC DETAIL TABLES (1:1 with applications) ----------
create table copyrights (
  application_id   uuid primary key references applications(id) on delete cascade,
  work_type        text not null,      -- literary, musical, artistic, audiovisual, software...
  creation_date    date,
  is_published     boolean default false,
  publication_date date,
  language         text
);

create table trademarks (
  application_id   uuid primary key references applications(id) on delete cascade,
  mark_text        text not null,
  mark_type        text not null,      -- word, figurative, combined, sound
  nice_classes     int[] not null,
  goods_services   text not null,
  colors_claimed   text,
  logo_path        text
);
create index trademarks_mark_trgm on trademarks using gin (mark_text gin_trgm_ops);

create table patents (
  application_id   uuid primary key references applications(id) on delete cascade,
  patent_kind      text not null default 'invention',   -- invention, utility model
  technical_field  text,
  abstract         text not null,
  claims           text not null,
  priority_date    date,
  priority_country text
);

create table industrial_designs (
  application_id   uuid primary key references applications(id) on delete cascade,
  product          text not null,
  locarno_class    text,
  novelty_statement text
);

create table software_registrations (
  application_id   uuid primary key references applications(id) on delete cascade,
  version          text,
  languages        text,
  license_spdx     text,               -- MIT, GPL-3.0-only, Apache-2.0 ...
  repository_url   text,
  is_open_source   boolean default false,
  dpg_score        int                 -- 0-9 from compliance assessment
);

create table business_names (
  application_id   uuid primary key references applications(id) on delete cascade,
  business_type    text not null,      -- sole proprietorship, partnership
  nature_of_business text not null,
  principal_address text not null
);

-- ---------- STATUS HISTORY ----------
create table status_history (
  id              bigserial primary key,
  application_id  uuid not null references applications(id) on delete cascade,
  from_status     app_status,
  to_status       app_status not null,
  note            text,
  changed_by      uuid references profiles(id),
  changed_at      timestamptz not null default now()
);

-- ---------- DOCUMENTS ----------
create table documents (
  id              uuid primary key default uuid_generate_v4(),
  application_id  uuid not null references applications(id) on delete cascade,
  uploaded_by     uuid not null references profiles(id),
  doc_type        text not null,      -- id_card, specimen, drawing, source_code, power_of_attorney...
  file_name       text not null,
  storage_path    text not null unique,
  mime_type       text,
  size_bytes      bigint check (size_bytes <= 10485760),
  uploaded_at     timestamptz not null default now()
);

-- ---------- PAYMENTS (simulated gateway) ----------
create table payments (
  id              uuid primary key default uuid_generate_v4(),
  application_id  uuid not null references applications(id) on delete cascade,
  payer_id        uuid not null references profiles(id),
  amount_sle      numeric(12,2) not null,
  method          pay_method not null,
  payer_msisdn    text,
  transaction_ref text unique not null,
  status          pay_status not null default 'pending',
  verified_by     uuid references profiles(id),
  paid_at         timestamptz not null default now()
);

-- ---------- NOTIFICATIONS ----------
create table notifications (
  id          bigserial primary key,
  user_id     uuid not null references profiles(id) on delete cascade,
  title       text not null,
  body        text,
  link        text,
  is_read     boolean not null default false,
  created_at  timestamptz not null default now()
);
create index on notifications(user_id, is_read);

-- ---------- EXAMINER NOTES ----------
create table examiner_notes (
  id              bigserial primary key,
  application_id  uuid not null references applications(id) on delete cascade,
  author_id       uuid not null references profiles(id),
  note            text not null,
  is_internal     boolean not null default true,
  created_at      timestamptz not null default now()
);

-- ---------- COMPLIANCE ASSESSMENTS (DPG standard self-check) ----------
create table compliance_assessments (
  id              uuid primary key default uuid_generate_v4(),
  user_id         uuid not null references profiles(id) on delete cascade,
  project_name    text not null,
  answers         jsonb not null,     -- {indicator_1: true, ...}
  score           int not null,
  recommended_license text,
  created_at      timestamptz not null default now()
);

-- ---------- AUDIT LOGS ----------
create table audit_logs (
  id          bigserial primary key,
  actor_id    uuid,
  action      text not null,          -- INSERT / UPDATE / DELETE
  table_name  text not null,
  record_id   text,
  old_data    jsonb,
  new_data    jsonb,
  created_at  timestamptz not null default now()
);

-- =====================================================================
--  TRIGGERS / BUSINESS LOGIC
-- =====================================================================
create or replace function public.touch_updated_at() returns trigger language plpgsql as
$$ begin new.updated_at = now(); return new; end $$;
create trigger trg_apps_touch before update on applications
  for each row execute function touch_updated_at();

-- reference number on submit, registration number + expiry on grant
create or replace function public.app_lifecycle() returns trigger
language plpgsql security definer set search_path = public as $$
declare code text;
begin
  code := case new.ip_type when 'copyright' then 'CR' when 'trademark' then 'TM'
          when 'patent' then 'PT' when 'industrial_design' then 'ID'
          when 'software' then 'SW' else 'BN' end;
  if new.status = 'submitted' and new.reference_no is null then
    new.reference_no := format('OARG/%s/%s/%s', code, to_char(now(),'YYYY'), lpad(nextval('app_seq')::text,6,'0'));
    new.submitted_at := now();
  end if;
  if new.status = 'registered' and new.registration_no is null then
    new.registration_no := format('SL-%s-%s-%s', code, to_char(now(),'YYYY'), upper(substr(md5(new.id::text),1,6)));
    new.decided_at := now();
    new.expires_at := (now() + case new.ip_type
        when 'trademark' then interval '10 years' when 'patent' then interval '20 years'
        when 'industrial_design' then interval '5 years' when 'business_name' then interval '1 year'
        else interval '70 years' end)::date;
  end if;
  if new.status = 'rejected' then new.decided_at := now(); end if;
  return new;
end $$;
create trigger trg_app_lifecycle before insert or update of status on applications
  for each row execute function app_lifecycle();

-- status history + notification to applicant
create or replace function public.app_status_changed() returns trigger
language plpgsql security definer set search_path = public as $$
declare msg text;
begin
  if tg_op = 'UPDATE' and new.status is not distinct from old.status then return new; end if;
  insert into status_history(application_id, from_status, to_status, changed_by)
  values (new.id, case when tg_op='UPDATE' then old.status end, new.status, auth.uid());
  if new.status <> 'draft' then
    msg := case new.status
      when 'submitted' then 'Your application has been received and assigned reference ' || new.reference_no
      when 'under_examination' then 'An examiner has started reviewing your application.'
      when 'info_requested' then 'The examiner needs more information. Please check your application.'
      when 'published' then 'Your application has been published for opposition (60 days).'
      when 'registered' then 'Congratulations! Registration granted: ' || new.registration_no
      when 'rejected' then 'Your application was not approved. See examiner remarks.'
      else 'Status updated to ' || new.status end;
    insert into notifications(user_id, title, body, link)
    values (new.applicant_id, initcap(replace(new.status::text,'_',' ')) || ' – ' || new.title, msg,
            '/applications/' || new.id);
  end if;
  return new;
end $$;
create trigger trg_app_status after insert or update of status on applications
  for each row execute function app_status_changed();

-- generic audit trigger
create or replace function public.audit() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  insert into audit_logs(actor_id, action, table_name, record_id, old_data, new_data)
  values (auth.uid(), tg_op, tg_table_name,
          coalesce((case when tg_op='DELETE' then to_jsonb(old) else to_jsonb(new) end)->>'id',''),
          case when tg_op <> 'INSERT' then to_jsonb(old) end,
          case when tg_op <> 'DELETE' then to_jsonb(new) end);
  return coalesce(new, old);
end $$;
create trigger audit_applications after insert or update or delete on applications for each row execute function audit();
create trigger audit_payments     after insert or update or delete on payments     for each row execute function audit();
create trigger audit_documents    after insert or delete            on documents    for each row execute function audit();
create trigger audit_profiles     after update or delete            on profiles     for each row execute function audit();
create trigger audit_fees         after insert or update or delete on fee_schedule for each row execute function audit();

-- prevent applicants escalating their own role
create or replace function public.guard_role() returns trigger language plpgsql security definer set search_path = public as $$
begin
  -- auth.uid() is null when run from SQL editor / service role -> allowed
  if new.role is distinct from old.role and auth.uid() is not null and coalesce(my_role()::text,'') <> 'admin' then
    raise exception 'Only administrators can change roles';
  end if;
  return new;
end $$;
create trigger trg_guard_role before update on profiles for each row execute function guard_role();

-- =====================================================================
--  RPCs
-- =====================================================================
-- trademark similarity search (fuzzy) – used before filing
create or replace function public.similar_marks(q text, min_sim real default 0.3)
returns table(application_id uuid, mark_text text, nice_classes int[], status app_status, similarity real)
language sql stable security definer set search_path = public as $$
  select t.application_id, t.mark_text, t.nice_classes, a.status, similarity(lower(t.mark_text), lower(q))
  from trademarks t join applications a on a.id = t.application_id
  where a.status not in ('draft','rejected','withdrawn')
    and similarity(lower(t.mark_text), lower(q)) >= min_sim
  order by 5 desc limit 10 $$;

-- public register / certificate verification
create or replace view public_register with (security_invoker = false) as
  select a.id, a.reference_no, a.registration_no, a.ip_type, a.title, a.status,
         a.submitted_at, a.decided_at, a.expires_at, p.full_name as owner_name, p.organization
  from applications a join profiles p on p.id = a.applicant_id
  where a.status in ('published','registered');
grant select on public_register to anon, authenticated;

-- dashboard stats for staff
create or replace function public.admin_stats() returns jsonb
language plpgsql stable security definer set search_path = public as $$
begin
  if not is_staff() then raise exception 'forbidden'; end if;
  return jsonb_build_object(
    'total_apps',  (select count(*) from applications where status <> 'draft'),
    'pending',     (select count(*) from applications where status in ('submitted','under_examination','info_requested')),
    'registered',  (select count(*) from applications where status = 'registered'),
    'rejected',    (select count(*) from applications where status = 'rejected'),
    'users',       (select count(*) from profiles),
    'revenue',     (select coalesce(sum(amount_sle),0) from payments where status = 'verified'),
    'by_type',     (select coalesce(jsonb_object_agg(ip_type, c),'{}') from (select ip_type, count(*) c from applications where status<>'draft' group by 1) x),
    'by_status',   (select coalesce(jsonb_object_agg(status, c),'{}') from (select status, count(*) c from applications group by 1) x),
    'monthly',     (select coalesce(jsonb_agg(jsonb_build_object('month', m, 'count', c) order by m),'[]')
                    from (select to_char(date_trunc('month', submitted_at),'YYYY-MM') m, count(*) c
                          from applications where submitted_at > now() - interval '12 months' group by 1) y)
  );
end $$;

-- =====================================================================
--  ROW LEVEL SECURITY
-- =====================================================================
alter table profiles               enable row level security;
alter table fee_schedule           enable row level security;
alter table applications           enable row level security;
alter table application_parties    enable row level security;
alter table copyrights             enable row level security;
alter table trademarks             enable row level security;
alter table patents                enable row level security;
alter table industrial_designs     enable row level security;
alter table software_registrations enable row level security;
alter table business_names         enable row level security;
alter table status_history         enable row level security;
alter table documents              enable row level security;
alter table payments               enable row level security;
alter table notifications          enable row level security;
alter table examiner_notes         enable row level security;
alter table compliance_assessments enable row level security;
alter table audit_logs             enable row level security;

-- profiles
create policy "own or staff read"  on profiles for select using (id = auth.uid() or is_staff());
create policy "own update"         on profiles for update using (id = auth.uid() or my_role() = 'admin');

-- fees: everyone reads, admin writes
create policy "fees read"  on fee_schedule for select using (true);
create policy "fees admin" on fee_schedule for all using (my_role() = 'admin') with check (my_role() = 'admin');

-- applications
create policy "app read"   on applications for select using (applicant_id = auth.uid() or is_staff());
create policy "app insert" on applications for insert with check (applicant_id = auth.uid() and status in ('draft','submitted'));
create policy "app update own" on applications for update
  using (applicant_id = auth.uid() and status in ('draft','info_requested'))
  with check (applicant_id = auth.uid() and status in ('draft','submitted','withdrawn'));
create policy "app update staff" on applications for update using (is_staff());
create policy "app delete draft" on applications for delete using (applicant_id = auth.uid() and status = 'draft');

-- child tables: access follows the parent application
do $$
declare t text;
begin
  foreach t in array array['application_parties','copyrights','trademarks','patents','industrial_designs',
                           'software_registrations','business_names'] loop
    execute format($f$
      create policy "%1$s rw" on %1$I for all
      using (exists (select 1 from applications a where a.id = application_id and (a.applicant_id = auth.uid() or is_staff())))
      with check (exists (select 1 from applications a where a.id = application_id and (a.applicant_id = auth.uid() or is_staff())))
    $f$, t);
  end loop;
end $$;

create policy "history read" on status_history for select
  using (exists (select 1 from applications a where a.id = application_id and (a.applicant_id = auth.uid() or is_staff())));

create policy "docs read"   on documents for select
  using (exists (select 1 from applications a where a.id = application_id and (a.applicant_id = auth.uid() or is_staff())));
create policy "docs insert" on documents for insert with check (uploaded_by = auth.uid()
  and exists (select 1 from applications a where a.id = application_id and (a.applicant_id = auth.uid() or is_staff())));
create policy "docs delete" on documents for delete using (uploaded_by = auth.uid());

create policy "pay read"   on payments for select using (payer_id = auth.uid() or is_staff());
create policy "pay insert" on payments for insert with check (payer_id = auth.uid() and status = 'pending');
create policy "pay staff"  on payments for update using (is_staff());

create policy "notif own" on notifications for select using (user_id = auth.uid());
create policy "notif upd" on notifications for update using (user_id = auth.uid());
create policy "notif del" on notifications for delete using (user_id = auth.uid());

create policy "notes read" on examiner_notes for select using (is_staff() or (not is_internal and
  exists (select 1 from applications a where a.id = application_id and a.applicant_id = auth.uid())));
create policy "notes write" on examiner_notes for insert with check (is_staff() and author_id = auth.uid());

create policy "dpg own" on compliance_assessments for all using (user_id = auth.uid() or is_staff())
  with check (user_id = auth.uid());

create policy "audit admin" on audit_logs for select using (my_role() = 'admin');

-- realtime
alter publication supabase_realtime add table notifications, applications;

-- =====================================================================
--  STORAGE  (private bucket, 10 MB, whitelisted types)
-- =====================================================================
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('documents','documents', false, 10485760,
        array['application/pdf','image/png','image/jpeg','application/zip','text/plain',
              'application/vnd.openxmlformats-officedocument.wordprocessingml.document'])
on conflict (id) do nothing;

-- path convention: {user_id}/{application_id}/{file}
create policy "doc upload own folder" on storage.objects for insert to authenticated
  with check (bucket_id = 'documents' and (storage.foldername(name))[1] = auth.uid()::text);
create policy "doc read own or staff" on storage.objects for select to authenticated
  using (bucket_id = 'documents' and ((storage.foldername(name))[1] = auth.uid()::text or is_staff()));
create policy "doc delete own" on storage.objects for delete to authenticated
  using (bucket_id = 'documents' and (storage.foldername(name))[1] = auth.uid()::text);

-- =====================================================================
--  SEED: fee schedule (SLE). Start low; administrators adjust in-app.
-- =====================================================================
insert into fee_schedule(ip_type, item, amount_sle) values
 ('copyright','Filing & registration',1),
 ('trademark','Filing fee (per class)',1), ('trademark','Registration fee',1),
 ('patent','Filing fee',2), ('patent','Examination fee',3),
 ('industrial_design','Filing & registration',2),
 ('software','Registration & deposit',1),
 ('business_name','Registration',1);

-- After creating your first account, make it admin:
--   update profiles set role = 'admin' where email = 'you@example.com';
