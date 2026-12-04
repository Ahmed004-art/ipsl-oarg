-- 006: opponents cannot read other people's applications, so the eligibility
-- check must run as a SECURITY DEFINER function (bug found by e2e test TC30).
create or replace function public.can_oppose(app uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from applications a
    where a.id = app and a.status = 'published' and a.applicant_id <> auth.uid()
      and now() <= a.published_at + interval '60 days')
$$;
drop policy if exists "opp insert during window" on oppositions;
create policy "opp insert during window" on oppositions for insert to authenticated
  with check (opponent_id = auth.uid() and is_active_user() and can_oppose(application_id));
