alter table public.cosmetic_catalog drop constraint if exists cosmetic_catalog_slot_check;
alter table public.cosmetic_catalog add constraint cosmetic_catalog_slot_check
check (slot = any(array['frame','entry_effect','profile_badge','banner','profile_card','vehicle','room_effect']::text[]));