-- Allow authenticated clients to read only the public Android update record.
-- All other app_settings records remain restricted to the official administrator.
drop policy if exists "public reads android update config" on public.app_settings;
create policy "public reads android update config"
on public.app_settings
for select
to authenticated
using (setting_key = 'android_update');

insert into public.app_settings (setting_key, setting_value, description)
values (
  'android_update',
  jsonb_build_object(
    'latest_version', '1.0.0',
    'latest_build', 3,
    'minimum_supported_build', 3,
    'download_url', null,
    'store_url', null,
    'release_notes', 'Versão inicial do atualizador remoto do Nativa6.'
  ),
  'Configuração pública de versão e atualização do aplicativo Android.'
)
on conflict (setting_key) do nothing;
