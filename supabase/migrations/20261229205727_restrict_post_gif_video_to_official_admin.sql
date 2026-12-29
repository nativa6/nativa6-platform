drop policy if exists "users create posts with official media restriction" on public.posts;
create policy "users create posts with official media restriction"
on public.posts for insert to authenticated
with check (
  author_id = (select auth.uid())
  and (
    (select private.is_official_admin())
    or (
      media_type = 'image'
      and (
        media_url is null
        or (
          position('/storage/v1/object/public/post-media/' || (select auth.uid())::text || '/' in media_url) > 0
          and media_url !~* '\\.(gif|mp4|mov|webm)(\\?.*)?$'
        )
      )
    )
  )
);

drop policy if exists "users update own posts" on public.posts;
create policy "users update own posts with official media restriction"
on public.posts for update to authenticated
using (author_id = (select auth.uid()))
with check (
  author_id = (select auth.uid())
  and (
    (select private.is_official_admin())
    or (
      media_type = 'image'
      and (
        media_url is null
        or (
          position('/storage/v1/object/public/post-media/' || (select auth.uid())::text || '/' in media_url) > 0
          and media_url !~* '\\.(gif|mp4|mov|webm)(\\?.*)?$'
        )
      )
    )
  )
);

drop policy if exists "post media upload own folder" on storage.objects;
create policy "post media upload own folder"
on storage.objects for insert to authenticated
with check (
  bucket_id = 'post-media'
  and (storage.foldername(name))[1] = (select auth.uid())::text
  and (
    (metadata->>'mimetype') in ('image/jpeg','image/png','image/webp')
    or (select private.is_official_admin())
  )
);

drop policy if exists "post media update own folder" on storage.objects;
create policy "post media update own folder"
on storage.objects for update to authenticated
using (
  bucket_id = 'post-media'
  and (storage.foldername(name))[1] = (select auth.uid())::text
)
with check (
  bucket_id = 'post-media'
  and (storage.foldername(name))[1] = (select auth.uid())::text
  and (
    (metadata->>'mimetype') in ('image/jpeg','image/png','image/webp')
    or (select private.is_official_admin())
  )
);
