alter table public.posts
  add column if not exists media_type text not null default 'image'
  check (media_type in ('image','gif','video'));

drop policy if exists "users create posts" on public.posts;
create policy "users create posts with official media restriction"
on public.posts for insert to authenticated
with check (
  author_id = (select auth.uid())
  and (media_type = 'image' or (select private.is_official_admin()))
);

create table if not exists public.room_cover_requests (
  id uuid primary key default gen_random_uuid(),
  room_id uuid not null references public.rooms(id) on delete cascade,
  owner_id uuid not null references public.profiles(id) on delete cascade,
  cover_url text not null,
  media_type text not null default 'image' check (media_type in ('image','gif')),
  status text not null default 'pending' check (status in ('pending','approved','rejected')),
  reviewed_by uuid references public.profiles(id),
  reviewed_at timestamptz,
  created_at timestamptz not null default now(),
  constraint room_cover_url_not_empty check (length(btrim(cover_url)) > 0)
);
create index if not exists room_cover_requests_pending_idx on public.room_cover_requests(status, created_at desc);
alter table public.room_cover_requests enable row level security;

create policy "room owners submit cover requests" on public.room_cover_requests
for insert to authenticated with check (
  owner_id = (select auth.uid()) and status = 'pending'
  and exists (select 1 from public.rooms r where r.id = room_id and r.owner_id = (select auth.uid()) and r.is_archived = false)
);
create policy "owners and official admin read cover requests" on public.room_cover_requests
for select to authenticated using (owner_id = (select auth.uid()) or (select private.is_official_admin()));
create policy "official admin updates cover requests" on public.room_cover_requests
for update to authenticated using ((select private.is_official_admin())) with check ((select private.is_official_admin()));

create or replace function public.submit_room_cover_request(p_room_id uuid,p_cover_url text,p_media_type text default 'image')
returns uuid language plpgsql security definer set search_path = '' as $function$
declare v_user uuid := auth.uid(); v_request_id uuid;
begin
  if v_user is null then raise exception 'É necessário entrar na conta.'; end if;
  if p_media_type not in ('image','gif') then raise exception 'Formato de capa inválido.'; end if;
  if p_cover_url is null or length(btrim(p_cover_url)) < 20
     or position('/storage/v1/object/public/room-covers/' || v_user::text || '/' in p_cover_url) = 0 then
    raise exception 'A imagem precisa estar na pasta de capas da sua conta.';
  end if;
  if not exists(select 1 from public.rooms where id=p_room_id and owner_id=v_user and is_archived=false) then
    raise exception 'Somente o dono da sala pode solicitar uma capa.';
  end if;
  if exists(select 1 from public.room_cover_requests where room_id=p_room_id and status='pending') then
    raise exception 'Já existe uma capa aguardando aprovação para esta sala.';
  end if;
  insert into public.room_cover_requests(room_id,owner_id,cover_url,media_type)
  values(p_room_id,v_user,p_cover_url,p_media_type) returning id into v_request_id;
  return v_request_id;
end; $function$;

create or replace function public.review_room_cover_request(p_request_id uuid,p_approve boolean)
returns void language plpgsql security definer set search_path = '' as $function$
declare v_request public.room_cover_requests%rowtype;
begin
  if auth.uid() is null or not private.is_official_admin() then
    raise exception 'Somente o administrador oficial pode aprovar capas.';
  end if;
  select * into v_request from public.room_cover_requests where id=p_request_id and status='pending' for update;
  if not found then raise exception 'Solicitação não encontrada ou já analisada.'; end if;
  update public.room_cover_requests set status=case when p_approve then 'approved' else 'rejected' end,
    reviewed_by=auth.uid(),reviewed_at=now() where id=p_request_id;
  if p_approve then
    update public.rooms set cover_url=v_request.cover_url,updated_at=now()
    where id=v_request.room_id and owner_id=v_request.owner_id and is_archived=false;
    if not found then raise exception 'A sala não está mais disponível.'; end if;
  end if;
end; $function$;

revoke all on function public.submit_room_cover_request(uuid,text,text) from public,anon;
grant execute on function public.submit_room_cover_request(uuid,text,text) to authenticated;
revoke all on function public.review_room_cover_request(uuid,boolean) from public,anon;
grant execute on function public.review_room_cover_request(uuid,boolean) to authenticated;

update storage.buckets set allowed_mime_types=array['image/jpeg','image/png','image/webp','image/gif']
where id='room-covers';
update storage.buckets set allowed_mime_types=array['image/jpeg','image/png','image/webp','image/gif','video/mp4','video/quicktime','video/webm'],
  file_size_limit=52428800 where id='post-media';

do $$ begin
  alter publication supabase_realtime add table public.room_cover_requests;
exception when duplicate_object then null;
end $$;
