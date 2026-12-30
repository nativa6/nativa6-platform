-- Role-based administrative access for Nativa6.
-- The existing public ID 1 administrator is preserved and migrated into user_roles.
create table if not exists public.user_roles (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null unique references public.profiles(id) on delete cascade,
  role text not null check (role in ('admin','moderator')),
  granted_by uuid references public.profiles(id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index if not exists user_roles_role_idx on public.user_roles(role);
alter table public.user_roles enable row level security;
revoke all on public.user_roles from anon, public;
grant select on public.user_roles to authenticated;
drop policy if exists "administrators read user roles" on public.user_roles;
create policy "administrators read user roles" on public.user_roles for select to authenticated using (private.is_official_admin());

insert into public.user_roles(user_id,role,granted_by)
select p.id, case when p.role::text='admin' or p.public_id=1 then 'admin' else 'moderator' end, p.id
from public.profiles p where p.role::text in ('admin','moderator') or p.public_id=1
on conflict(user_id) do update set role=excluded.role,updated_at=now();

create or replace function private.is_official_admin()
returns boolean language sql stable security definer set search_path=''
as $$
  select auth.uid() is not null and (
    exists(select 1 from public.user_roles r where r.user_id=auth.uid() and r.role='admin')
    or exists(select 1 from public.profiles p where p.id=auth.uid() and p.public_id=1 and p.role::text='admin')
  );
$$;
create or replace function private.is_moderator()
returns boolean language sql stable security definer set search_path=''
as $$
  select auth.uid() is not null and (
    private.is_official_admin()
    or exists(select 1 from public.user_roles r where r.user_id=auth.uid() and r.role='moderator')
  );
$$;
revoke all on function private.is_official_admin() from public,anon;
revoke all on function private.is_moderator() from public,anon;
grant execute on function private.is_official_admin() to authenticated;
grant execute on function private.is_moderator() to authenticated;

drop policy if exists "administrators read all profiles" on public.profiles;
create policy "administrators read all profiles" on public.profiles for select to authenticated using (private.is_moderator());

create or replace function public.admin_set_user_role(p_target_public_id bigint,p_role text)
returns void language plpgsql security definer set search_path=''
as $$
declare v_target uuid; v_role text:=lower(btrim(coalesce(p_role,''))); v_actor uuid:=auth.uid();
begin
  if v_actor is null or not private.is_official_admin() then raise exception 'Somente administradores podem gerenciar cargos.'; end if;
  if v_role not in ('admin','moderator','user') then raise exception 'Cargo inválido.'; end if;
  select id into v_target from public.profiles where public_id=p_target_public_id for update;
  if v_target is null then raise exception 'Usuário não encontrado.'; end if;
  if p_target_public_id=1 and v_role<>'admin' then raise exception 'O administrador público ID 1 não pode perder o cargo principal.'; end if;
  if v_role='user' then
    delete from public.user_roles where user_id=v_target;
    update public.profiles set role='user'::public.user_role,updated_at=now() where id=v_target;
  else
    insert into public.user_roles(user_id,role,granted_by) values(v_target,v_role,v_actor)
    on conflict(user_id) do update set role=excluded.role,granted_by=v_actor,updated_at=now();
    update public.profiles set role=v_role::public.user_role,updated_at=now() where id=v_target;
  end if;
  insert into public.admin_audit_log(actor_id,action,target_user_id,details)
  values(v_actor,'user_role_changed',v_target,jsonb_build_object('public_id',p_target_public_id,'role',v_role));
end;
$$;
revoke all on function public.admin_set_user_role(bigint,text) from public,anon;
grant execute on function public.admin_set_user_role(bigint,text) to authenticated;

create or replace function public.admin_review_report(p_report_id uuid,p_resolve boolean)
returns void language plpgsql security definer set search_path=''
as $$
declare v_report public.reports%rowtype;
begin
  if auth.uid() is null or not private.is_moderator() then raise exception 'Acesso de moderação negado.'; end if;
  select * into v_report from public.reports where id=p_report_id for update;
  if not found then raise exception 'Denúncia não encontrada.'; end if;
  update public.reports set status=case when p_resolve then 'resolved' else 'dismissed' end where id=p_report_id;
  insert into public.admin_audit_log(actor_id,action,target_user_id,details)
  values(auth.uid(),'report_reviewed',v_report.reported_user_id,jsonb_build_object('report_id',p_report_id,'status',case when p_resolve then 'resolved' else 'dismissed' end));
end;
$$;
revoke all on function public.admin_review_report(uuid,boolean) from public,anon;
grant execute on function public.admin_review_report(uuid,boolean) to authenticated;

create or replace function public.admin_close_room(p_room_id uuid)
returns void language plpgsql security definer set search_path=''
as $$
declare v_owner uuid; v_name text;
begin
  if auth.uid() is null or not private.is_official_admin() then raise exception 'Somente administradores podem fechar salas.'; end if;
  update public.rooms set is_live=false,is_archived=true,updated_at=now()
    where id=p_room_id and is_archived=false returning owner_id,name into v_owner,v_name;
  if not found then raise exception 'Sala não encontrada ou já encerrada.'; end if;
  update public.room_members set left_at=now(),seat_number=null,mic_muted=true where room_id=p_room_id and left_at is null;
  insert into public.admin_audit_log(actor_id,action,target_user_id,details)
  values(auth.uid(),'room_closed',v_owner,jsonb_build_object('room_id',p_room_id,'name',v_name));
end;
$$;
revoke all on function public.admin_close_room(uuid) from public,anon;
grant execute on function public.admin_close_room(uuid) to authenticated;

create or replace function public.admin_remove_room_member(p_room_id uuid,p_target_user_id uuid)
returns void language plpgsql security definer set search_path=''
as $$
declare v_owner uuid;
begin
  if auth.uid() is null or not private.is_moderator() then raise exception 'Acesso de moderação negado.'; end if;
  select owner_id into v_owner from public.rooms where id=p_room_id and is_archived=false;
  if v_owner is null then raise exception 'Sala não encontrada.'; end if;
  if v_owner=p_target_user_id then raise exception 'O dono da sala não pode ser removido.'; end if;
  update public.room_members set left_at=now(),seat_number=null,mic_muted=true
    where room_id=p_room_id and user_id=p_target_user_id and left_at is null;
  if not found then raise exception 'Usuário não está na sala.'; end if;
  insert into public.admin_audit_log(actor_id,action,target_user_id,details)
  values(auth.uid(),'room_member_removed',p_target_user_id,jsonb_build_object('room_id',p_room_id));
end;
$$;
revoke all on function public.admin_remove_room_member(uuid,uuid) from public,anon;
grant execute on function public.admin_remove_room_member(uuid,uuid) to authenticated;

create or replace function public.admin_delete_room_message(p_message_id uuid)
returns void language plpgsql security definer set search_path=''
as $$
declare v_room uuid; v_sender uuid;
begin
  if auth.uid() is null or not private.is_moderator() then raise exception 'Acesso de moderação negado.'; end if;
  select room_id,sender_id into v_room,v_sender from public.messages where id=p_message_id;
  if not found or v_room is null then raise exception 'Mensagem de sala não encontrada.'; end if;
  delete from public.messages where id=p_message_id;
  insert into public.admin_audit_log(actor_id,action,target_user_id,details)
  values(auth.uid(),'room_message_deleted',v_sender,jsonb_build_object('room_id',v_room,'message_id',p_message_id));
end;
$$;
revoke all on function public.admin_delete_room_message(uuid) from public,anon;
grant execute on function public.admin_delete_room_message(uuid) to authenticated;

create or replace function public.moderator_set_user_moderation(p_target_public_id bigint,p_action text,p_reason text)
returns void language plpgsql security definer set search_path=''
as $$
declare v_target uuid; v_action text:=lower(btrim(coalesce(p_action,''))); v_reason text:=left(btrim(coalesce(p_reason,'')),500);
begin
  if auth.uid() is null or not private.is_moderator() then raise exception 'Acesso de moderação negado.'; end if;
  if v_action not in ('account_ban','lift_account_ban','posting_restriction','lift_posting_restriction') then raise exception 'Ação inválida.'; end if;
  select id into v_target from public.profiles where public_id=p_target_public_id for update;
  if v_target is null then raise exception 'Usuário não encontrado.'; end if;
  if exists(select 1 from public.user_roles where user_id=v_target) or p_target_public_id=1 then raise exception 'Moderadores não podem moderar administradores ou outros moderadores.'; end if;
  if length(v_reason)<3 then raise exception 'Informe um motivo com pelo menos três caracteres.'; end if;
  if v_action like 'lift_%' then
    update public.user_moderation_actions set revoked_at=now() where target_user_id=v_target and action_type=replace(v_action,'lift_','') and revoked_at is null;
    if v_action='lift_account_ban' then update public.profiles set is_active=true,updated_at=now() where id=v_target; end if;
  else
    insert into public.user_moderation_actions(target_user_id,action_type,reason,is_permanent,expires_at,created_by)
    values(v_target,v_action,v_reason,true,null,auth.uid());
    if v_action='account_ban' then update public.profiles set is_active=false,updated_at=now() where id=v_target; end if;
  end if;
  insert into public.admin_audit_log(actor_id,action,target_user_id,details)
  values(auth.uid(),'moderator_'||v_action,v_target,jsonb_build_object('public_id',p_target_public_id,'reason',v_reason));
end;
$$;
revoke all on function public.moderator_set_user_moderation(bigint,text,text) from public,anon;
grant execute on function public.moderator_set_user_moderation(bigint,text,text) to authenticated;

create or replace function public.review_room_cover_request(p_request_id uuid,p_approve boolean)
returns void language plpgsql security definer set search_path=''
as $$
declare v_request public.room_cover_requests%rowtype;
begin
  if auth.uid() is null or not private.is_official_admin() then raise exception 'Somente administradores podem aprovar capas.'; end if;
  select * into v_request from public.room_cover_requests where id=p_request_id and status='pending' for update;
  if not found then raise exception 'Solicitação não encontrada ou já analisada.'; end if;
  update public.room_cover_requests set status=case when p_approve then 'approved' else 'rejected' end,reviewed_by=auth.uid(),reviewed_at=now() where id=p_request_id;
  if p_approve then
    update public.rooms set cover_url=v_request.cover_url,updated_at=now() where id=v_request.room_id and owner_id=v_request.owner_id and is_archived=false;
    if not found then raise exception 'A sala não está mais disponível.'; end if;
  end if;
  insert into public.admin_audit_log(actor_id,action,target_user_id,details)
  values(auth.uid(),case when p_approve then 'room_cover_approved' else 'room_cover_rejected' end,v_request.owner_id,jsonb_build_object('request_id',p_request_id,'room_id',v_request.room_id));
end;
$$;
revoke all on function public.review_room_cover_request(uuid,boolean) from public,anon;
grant execute on function public.review_room_cover_request(uuid,boolean) to authenticated;

-- Moderators may inspect reports and perform only the report workflow.
drop policy if exists "moderators read reports" on public.reports;
create policy "moderators read reports" on public.reports for select to authenticated using (private.is_moderator());

-- Every direct catalog create/edit/activation change is captured in the audit trail.
create or replace function private.audit_admin_catalog_mutation()
returns trigger language plpgsql security definer set search_path=''
as $$
declare v_action text; v_row jsonb; v_before jsonb; v_after jsonb;
begin
  if auth.uid() is null or not private.is_official_admin() then
    raise exception 'Somente administradores autenticados podem alterar catálogos.';
  end if;
  if tg_op='INSERT' then
    v_action:='created'; v_after:=to_jsonb(new); v_row:=v_after;
  elsif tg_op='UPDATE' then
    v_action:='updated'; v_before:=to_jsonb(old); v_after:=to_jsonb(new); v_row:=v_after;
  else
    v_action:='deleted'; v_before:=to_jsonb(old); v_row:=v_before;
  end if;
  insert into public.admin_audit_log(actor_id,action,details)
  values(auth.uid(),tg_table_name||'_'||v_action,jsonb_build_object('table',tg_table_name,'row',v_row,'before',v_before,'after',v_after));
  if tg_op='DELETE' then return old; end if;
  return new;
end;
$$;
revoke all on function private.audit_admin_catalog_mutation() from public,anon;
drop trigger if exists audit_gift_catalog_mutations on public.gift_catalog;
create trigger audit_gift_catalog_mutations after insert or update or delete on public.gift_catalog
for each row execute function private.audit_admin_catalog_mutation();
drop trigger if exists audit_cosmetic_catalog_mutations on public.cosmetic_catalog;
create trigger audit_cosmetic_catalog_mutations after insert or update or delete on public.cosmetic_catalog
for each row execute function private.audit_admin_catalog_mutation();
