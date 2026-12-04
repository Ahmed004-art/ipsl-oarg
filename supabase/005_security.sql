-- 005: enforce account suspension at the database level
create or replace function public.is_active_user() returns boolean
language sql stable security definer set search_path = public as
$$ select coalesce((select is_active from profiles where id = auth.uid()), false) $$;

drop policy if exists "app insert" on applications;
create policy "app insert" on applications for insert
  with check (applicant_id = auth.uid() and status in ('draft','submitted') and is_active_user());

drop policy if exists "pay insert" on payments;
create policy "pay insert" on payments for insert
  with check (payer_id = auth.uid() and status = 'pending' and is_active_user());

drop policy if exists "ticket create" on support_tickets;
create policy "ticket create" on support_tickets for insert with check (user_id = auth.uid() and is_active_user());

-- admins cannot suspend or demote themselves (prevents lock-out)
create or replace function public.guard_self_admin() returns trigger language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() = new.id and old.role = 'admin' and (new.role <> 'admin' or new.is_active = false) then
    raise exception 'You cannot remove your own administrator access';
  end if;
  return new;
end $$;
drop trigger if exists trg_guard_self_admin on profiles;
create trigger trg_guard_self_admin before update on profiles for each row execute function guard_self_admin();
