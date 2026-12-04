-- 004: profile pictures (public-read bucket, owner-write, 2 MB images only)
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('avatars','avatars', true, 2097152, array['image/png','image/jpeg','image/webp'])
on conflict (id) do nothing;

create policy "avatar upload own" on storage.objects for insert to authenticated
  with check (bucket_id = 'avatars' and (storage.foldername(name))[1] = auth.uid()::text);
create policy "avatar update own" on storage.objects for update to authenticated
  using (bucket_id = 'avatars' and (storage.foldername(name))[1] = auth.uid()::text);
create policy "avatar delete own" on storage.objects for delete to authenticated
  using (bucket_id = 'avatars' and (storage.foldername(name))[1] = auth.uid()::text);
create policy "avatar public read" on storage.objects for select
  using (bucket_id = 'avatars');

-- names + avatars of staff/applicants are needed in shared views (tickets, notes)
create or replace view public.profile_cards with (security_invoker = false) as
  select id, full_name, avatar_url, role from profiles;
grant select on public.profile_cards to authenticated;
