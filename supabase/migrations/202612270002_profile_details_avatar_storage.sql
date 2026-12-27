
-- Nativa6: private profile details, public privacy-filtered view and avatar bucket.
alter table public.profiles
  add column if not exists country text,
  add column if not exists updated_at timestamptz not null default now();

create table if not exists public.profile_details (
  user_id uuid primary key references public.profiles(id) on delete cascade,
  birth_date date,
  gender text,
  city text,
  interests text[] not null default '{}',
  relationship_status text,
  languages text[] not null default '{}',
  show_gender boolean not null default true,
  show_city boolean not null default true,
  show_interests boolean not null default true,
  show_relationship_status boolean not null default false,
  updated_at timestamptz not null default now(),
  constraint profile_details_birth_date_check
    check (birth_date is null or (birth_date <= current_date and birth_date >= date '1900-01-01'))
);

alter table public.profile_details enable row level security;
drop policy if exists "Users read own profile details" on public.profile_details;
create policy "Users read own profile details" on public.profile_details
  for select to authenticated using ((select auth.uid()) = user_id);
drop policy if exists "Users insert own profile details" on public.profile_details;
create policy "Users insert own profile details" on public.profile_details
  for insert to authenticated with check ((select auth.uid()) = user_id);
drop policy if exists "Users update own profile details" on public.profile_details;
create policy "Users update own profile details" on public.profile_details
  for update to authenticated using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

create or replace function public.handle_new_user()
returns trigger language plpgsql security definer set search_path = ''
as $$
declare raw_birth_date text;
begin
  insert into public.profiles (id, username, display_name, country)
  values (new.id, nullif(new.raw_user_meta_data ->> 'username', ''),
    coalesce(nullif(new.raw_user_meta_data ->> 'display_name', ''), 'Novo usuário'),
    nullif(new.raw_user_meta_data ->> 'country', ''))
  on conflict (id) do nothing;

  insert into public.wallets (user_id, balance) values (new.id, 0)
  on conflict (user_id) do nothing;

  raw_birth_date := nullif(new.raw_user_meta_data ->> 'birth_date', '');
  insert into public.profile_details (user_id, birth_date, gender, city, interests, relationship_status, languages)
  values (
    new.id,
    case when raw_birth_date is null then null else raw_birth_date::date end,
    nullif(new.raw_user_meta_data ->> 'gender', ''),
    nullif(new.raw_user_meta_data ->> 'city', ''),
    coalesce(array(select jsonb_array_elements_text(coalesce(new.raw_user_meta_data -> 'interests', '[]'::jsonb))), '{}'),
    nullif(new.raw_user_meta_data ->> 'relationship_status', ''),
    coalesce(array(select jsonb_array_elements_text(coalesce(new.raw_user_meta_data -> 'languages', '[]'::jsonb))), '{}')
  ) on conflict (user_id) do nothing;
  return new;
end;
$$;

create or replace view public.public_profiles with (security_invoker = false) as
select p.id, p.username, p.display_name, p.avatar_url, p.bio, p.country, p.is_verified, p.created_at,
  case when d.birth_date is null then null else extract(year from age(current_date, d.birth_date))::integer end as age,
  case when d.show_gender then d.gender else null end as gender,
  case when d.show_city then d.city else null end as city,
  case when d.show_interests then d.interests else '{}'::text[] end as interests,
  case when d.show_relationship_status then d.relationship_status else null end as relationship_status,
  d.languages
from public.profiles p left join public.profile_details d on d.user_id = p.id
where p.is_active = true;
grant select on public.public_profiles to authenticated;

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('avatars', 'avatars', true, 5242880, array['image/jpeg','image/png','image/webp'])
on conflict (id) do update set public = excluded.public,
  file_size_limit = excluded.file_size_limit, allowed_mime_types = excluded.allowed_mime_types;

drop policy if exists "Avatar files readable by owner folder" on storage.objects;
create policy "Avatar files readable by owner folder" on storage.objects
  for select to authenticated using (bucket_id = 'avatars' and (storage.foldername(name))[1] = (select auth.uid())::text);
drop policy if exists "Users upload own avatar" on storage.objects;
create policy "Users upload own avatar" on storage.objects
  for insert to authenticated with check (bucket_id = 'avatars' and (storage.foldername(name))[1] = (select auth.uid())::text);
drop policy if exists "Users replace own avatar" on storage.objects;
create policy "Users replace own avatar" on storage.objects
  for update to authenticated
  using (bucket_id = 'avatars' and (storage.foldername(name))[1] = (select auth.uid())::text)
  with check (bucket_id = 'avatars' and (storage.foldername(name))[1] = (select auth.uid())::text);
drop policy if exists "Users delete own avatar" on storage.objects;
create policy "Users delete own avatar" on storage.objects
  for delete to authenticated using (bucket_id = 'avatars' and (storage.foldername(name))[1] = (select auth.uid())::text);
