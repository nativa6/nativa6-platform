create or replace function public.refresh_my_account_status()
returns boolean language plpgsql security definer set search_path = '' as $$
declare v_user uuid:=auth.uid(); v_active_ban boolean; v_expired_count integer:=0;
begin
 if v_user is null then return false; end if;
 update public.user_moderation_actions set revoked_at=now()
 where target_user_id=v_user and action_type='account_ban' and revoked_at is null and not is_permanent and expires_at<=now();
 get diagnostics v_expired_count = row_count;
 select exists(select 1 from public.user_moderation_actions where target_user_id=v_user and action_type='account_ban' and revoked_at is null and (is_permanent or expires_at>now())) into v_active_ban;
 if not v_active_ban and v_expired_count>0 then update public.profiles set is_active=true,updated_at=now() where id=v_user; end if;
 return not v_active_ban;
end; $$;
revoke all on function public.refresh_my_account_status() from public,anon;
grant execute on function public.refresh_my_account_status() to authenticated;