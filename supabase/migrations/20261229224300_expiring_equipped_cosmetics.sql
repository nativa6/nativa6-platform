alter table public.user_equipped_cosmetics add column if not exists expires_at timestamptz;
update public.user_equipped_cosmetics e set expires_at=c.expires_at
from public.user_cosmetics c where c.user_id=e.user_id and c.cosmetic_id=e.cosmetic_id
and e.expires_at is distinct from c.expires_at;

create or replace function public.admin_grant_cosmetic_with_expiry(p_cosmetic_id uuid,p_target_public_id bigint,p_expires_at timestamptz default null)
returns boolean language plpgsql security definer set search_path = '' as $$
declare v_user uuid;
begin
 if auth.uid() is null or not private.is_official_admin() then raise exception 'Somente o administrador oficial pode enviar acessórios.'; end if;
 if p_expires_at is not null and p_expires_at <= now() then raise exception 'A validade precisa estar no futuro.'; end if;
 select id into v_user from public.profiles where public_id=p_target_public_id and is_active=true;
 if v_user is null then raise exception 'Usuário ativo não encontrado.'; end if;
 if not exists(select 1 from public.cosmetic_catalog where id=p_cosmetic_id and is_active=true) then raise exception 'Acessório não encontrado ou desativado.'; end if;
 insert into public.user_cosmetics(user_id,cosmetic_id,quantity,acquired_at,expires_at) values(v_user,p_cosmetic_id,1,now(),p_expires_at)
 on conflict(user_id,cosmetic_id) do update set quantity=public.user_cosmetics.quantity+1,acquired_at=now(),expires_at=excluded.expires_at;
 update public.user_equipped_cosmetics set expires_at=p_expires_at,updated_at=now() where user_id=v_user and cosmetic_id=p_cosmetic_id;
 insert into public.admin_audit_log(actor_id,action,target_user_id,details) values(auth.uid(),'cosmetic_granted_with_expiry',v_user,jsonb_build_object('cosmetic_id',p_cosmetic_id,'public_id',p_target_public_id,'expires_at',p_expires_at));
 return true;
end; $$;
revoke all on function public.admin_grant_cosmetic_with_expiry(uuid,bigint,timestamptz) from public,anon;
grant execute on function public.admin_grant_cosmetic_with_expiry(uuid,bigint,timestamptz) to authenticated;