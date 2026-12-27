alter table public.posts add column if not exists media_url text;
alter table public.rooms add column if not exists cover_url text;
comment on column public.posts.media_url is 'URL pública da imagem anexada à publicação';
comment on column public.rooms.cover_url is 'URL pública da imagem de capa da sala';