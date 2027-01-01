alter table public.user_cosmetics add column if not exists expires_at timestamptz;

create table if not exists public.user_moderation_actions (
  id uuid primary key default gen_random_uuid(),
  target_user_id uuid not null references public.profiles(id) on delete cascade,
  action_type text not null check (action_type in ('account_ban','posting_restriction','lift_account_ban','lift_posting_restriction')),
  reason text not null check (length(btrim(reason)) between 3 and 500),
  is_permanent boolean not null default false,
  expires_at timestamptz,
  created_by uuid not null references public.profiles(id),
  created_at timestamptz not null default now(),
  revoked_at timestamptz,
  check (is_permanent or expires_at is not null or action_type like 'lift_%')
);
create index if not exists user_moderation_target_active_idx on public.user_moderation_actions(target_user_id, action_type, expires_at) where revoked_at is null;
alter table public.user_moderation_actions enable row level security;
drop policy if exists user_moderation_admin_read on public.user_moderation_actions;
create policy user_moderation_admin_read on public.user_moderation_actions for select to authenticated using (private.is_official_admin());

create or replace function public.admin_set_user_moderation(p_target_public_id bigint,p_action text,p_expires_at timestamptz default null,p_permanent boolean default false,p_reason text default '')
returns uuid language plpgsql security definer set search_path = '' as $$
declare v_target uuid; v_action text := lower(btrim(coalesce(p_action,''))); v_reason text := left(btrim(coalesce(p_reason,'')),500); v_id uuid;
begin
 if auth.uid() is null or not private.is_official_admin() then raise exception 'Somente o administrador oficial pode aplicar moderação.'; end if;
 if p_target_public_id is null or p_target_public_id <= 0 then raise exception 'ID público inválido.'; end if;
 if v_action not in ('account_ban','posting_restriction','lift_account_ban','lift_posting_restriction') then raise exception 'Ação de moderação inválida.'; end if;
 if length(v_reason) < 3 then raise exception 'Informe o motivo da moderação.'; end if;
 if v_action not like 'lift_%' and not coalesce(p_permanent,false) and (p_expires_at is null or p_expires_at <= now()) then raise exception 'Informe uma data futura ou selecione a opção permanente.'; end if;
 select id into v_target from public.profiles where public_id=p_target_public_id for update;
 if v_target is null then raise exception 'Usuário não encontrado.'; end if;
 if v_action='lift_account_ban' then
  update public.user_moderation_actions set revoked_at=now() where target_user_id=v_target and action_type='account_ban' and revoked_at is null;
  update public.profiles set is_active=true,updated_at=now() where id=v_target;
 elsif v_action='lift_posting_restriction' then
  update public.user_moderation_actions set revoked_at=now() where target_user_id=v_target and action_type='posting_restriction' and revoked_at is null;
 else
  insert into public.user_moderation_actions(target_user_id,action_type,reason,is_permanent,expires_at,created_by)
  values(v_target,v_action,v_reason,coalesce(p_permanent,false),case when coalesce(p_permanent,false) then null else p_expires_at end,auth.uid()) returning id into v_id;
  if v_action='account_ban' then update public.profiles set is_active=false,updated_at=now() where id=v_target; end if;
 end if;
 insert into public.admin_audit_log(actor_id,action,target_user_id,details)
 values(auth.uid(),'moderation_'||v_action,v_target,jsonb_build_object('public_id',p_target_public_id,'reason',v_reason,'permanent',coalesce(p_permanent,false),'expires_at',p_expires_at));
 return coalesce(v_id,gen_random_uuid());
end; $$;
revoke all on function public.admin_set_user_moderation(bigint,text,timestamptz,boolean,text) from public,anon;
grant execute on function public.admin_set_user_moderation(bigint,text,timestamptz,boolean,text) to authenticated;

create or replace function public.refresh_my_account_status() returns boolean
language plpgsql security definer set search_path = '' as $$
declare v_user uuid := auth.uid(); v_active_ban boolean;
begin
 if v_user is null then return false; end if;
 update public.user_moderation_actions set revoked_at=now()
 where target_user_id=v_user and action_type='account_ban' and revoked_at is null and not is_permanent and expires_at <= now();
 select exists(select 1 from public.user_moderation_actions where target_user_id=v_user and action_type='account_ban' and revoked_at is null and (is_permanent or expires_at > now())) into v_active_ban;
 if not v_active_ban then update public.profiles set is_active=true,updated_at=now() where id=v_user and is_active=false; end if;
 return not v_active_ban;
end; $$;
revoke all on function public.refresh_my_account_status() from public,anon;
grant execute on function public.refresh_my_account_status() to authenticated;

create or replace function private.enforce_posting_restriction() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
 if exists(select 1 from public.user_moderation_actions m where m.target_user_id=auth.uid() and m.action_type='posting_restriction' and m.revoked_at is null and (m.is_permanent or m.expires_at > now())) then
  raise exception 'Sua permissão para publicar está temporariamente suspensa.';
 end if;
 return new;
end; $$;
drop trigger if exists enforce_posting_restriction on public.posts;
create trigger enforce_posting_restriction before insert on public.posts for each row execute function private.enforce_posting_restriction();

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
 insert into public.admin_audit_log(actor_id,action,target_user_id,details) values(auth.uid(),'cosmetic_granted_with_expiry',v_user,jsonb_build_object('cosmetic_id',p_cosmetic_id,'public_id',p_target_public_id,'expires_at',p_expires_at));
 return true;
end; $$;
revoke all on function public.admin_grant_cosmetic_with_expiry(uuid,bigint,timestamptz) from public,anon;
grant execute on function public.admin_grant_cosmetic_with_expiry(uuid,bigint,timestamptz) to authenticated;
