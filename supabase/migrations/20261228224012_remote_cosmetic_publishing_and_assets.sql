-- Server-side publishing and remote delivery for Nativa6 cosmetics.
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('cosmetics','cosmetics',true,10485760,array['image/png','image/jpeg','image/webp','image/gif']::text[])
on conflict (id) do update set public=excluded.public,file_size_limit=excluded.file_size_limit,allowed_mime_types=excluded.allowed_mime_types;

drop policy if exists "cosmetics assets are publicly readable" on storage.objects;
create policy "cosmetics assets are publicly readable" on storage.objects for select to public using (bucket_id='cosmetics');
drop policy if exists "official admin uploads cosmetics" on storage.objects;
create policy "official admin uploads cosmetics" on storage.objects for insert to authenticated with check (bucket_id='cosmetics' and private.is_official_admin());
drop policy if exists "official admin updates cosmetics" on storage.objects;
create policy "official admin updates cosmetics" on storage.objects for update to authenticated using (bucket_id='cosmetics' and private.is_official_admin()) with check (bucket_id='cosmetics' and private.is_official_admin());
drop policy if exists "official admin deletes cosmetics" on storage.objects;
create policy "official admin deletes cosmetics" on storage.objects for delete to authenticated using (bucket_id='cosmetics' and private.is_official_admin());

alter table public.cosmetic_catalog drop constraint if exists cosmetic_catalog_slot_check;
alter table public.cosmetic_catalog add constraint cosmetic_catalog_slot_check check (slot = any (array['frame','entry_effect','profile_badge','banner']::text[]));
alter table public.user_equipped_cosmetics drop constraint if exists user_equipped_cosmetics_slot_check;
alter table public.user_equipped_cosmetics add constraint user_equipped_cosmetics_slot_check check (slot = any (array['frame','entry_effect','profile_badge','banner']::text[]));

do $$
begin
  if not exists (select 1 from pg_constraint where conrelid='public.user_equipped_cosmetics'::regclass and conname='user_equipped_cosmetics_cosmetic_id_fkey') then
    alter table public.user_equipped_cosmetics add constraint user_equipped_cosmetics_cosmetic_id_fkey foreign key (cosmetic_id) references public.cosmetic_catalog(id) on delete cascade;
  end if;
end $$;

drop policy if exists "authenticated users read active equipped cosmetics" on public.user_equipped_cosmetics;
create policy "authenticated users read active equipped cosmetics" on public.user_equipped_cosmetics for select to authenticated using (is_active=true);

create or replace function private.grant_auto_cosmetics_to_profile()
returns trigger language plpgsql security definer set search_path=''
as $$
begin
  insert into public.user_cosmetics(user_id,cosmetic_id,quantity,acquired_at)
  select new.id,c.id,1,now() from public.cosmetic_catalog c
  where c.is_active=true and c.metadata @> '{"auto_grant": true}'::jsonb
  on conflict(user_id,cosmetic_id) do nothing;
  return new;
end $$;
revoke all on function private.grant_auto_cosmetics_to_profile() from public,anon,authenticated;
drop trigger if exists grant_auto_cosmetics_on_profile_create on public.profiles;
create trigger grant_auto_cosmetics_on_profile_create after insert on public.profiles for each row execute function private.grant_auto_cosmetics_to_profile();

create or replace function public.publish_cosmetic(p_name text,p_slot text,p_description text,p_asset_url text,p_animation_key text default null,p_metadata jsonb default '{}'::jsonb,p_grant_to_all boolean default true)
returns uuid language plpgsql security definer set search_path=''
as $$
declare v_id uuid; v_grant boolean:=coalesce(p_grant_to_all,true);
begin
  if not private.is_official_admin() then raise exception 'Somente o administrador oficial pode publicar acessórios.'; end if;
  if p_name is null or length(btrim(p_name)) not between 1 and 80 then raise exception 'O nome deve ter entre 1 e 80 caracteres.'; end if;
  if p_slot not in ('frame','entry_effect','profile_badge','banner') then raise exception 'Categoria de acessório inválida.'; end if;
  if p_asset_url is null or p_asset_url not like 'https://gxjtqltkcfmuerngucba.supabase.co/storage/v1/object/public/cosmetics/%' then raise exception 'O arquivo precisa estar no armazenamento público de cosméticos do Nativa6.'; end if;
  insert into public.cosmetic_catalog(name,slot,description,asset_url,animation_key,metadata,is_active,created_by)
  values(btrim(p_name),p_slot,coalesce(btrim(p_description),''),p_asset_url,nullif(btrim(coalesce(p_animation_key,'')),''),coalesce(p_metadata,'{}'::jsonb)||jsonb_build_object('auto_grant',v_grant),true,auth.uid())
  returning id into v_id;
  if v_grant then
    insert into public.user_cosmetics(user_id,cosmetic_id,quantity,acquired_at)
    select p.id,v_id,1,now() from public.profiles p
    on conflict(user_id,cosmetic_id) do nothing;
  end if;
  return v_id;
end $$;
revoke all on function public.publish_cosmetic(text,text,text,text,text,jsonb,boolean) from public,anon;
grant execute on function public.publish_cosmetic(text,text,text,text,text,jsonb,boolean) to authenticated;
