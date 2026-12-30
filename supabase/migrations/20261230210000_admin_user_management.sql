-- Nativa6: gestão segura de usuários e moderação temporária.
create or replace function public.admin_get_user_details(p_target_public_id bigint)
returns jsonb language plpgsql stable security definer set search_path=''
as $$
declare v_profile jsonb;v_actions jsonb;v_target uuid;
begin
 if auth.uid() is null or not private.is_moderator() then raise exception 'Acesso administrativo não autorizado.';end if;
 select p.id,jsonb_build_object('id',p.id,'public_id',p.public_id,'username',p.username,'display_name',p.display_name,'bio',p.bio,'avatar_url',p.avatar_url,'role',p.role,'is_verified',p.is_verified,'is_active',p.is_active,'created_at',p.created_at,'updated_at',p.updated_at,'country',p.country) into v_target,v_profile from public.profiles p where p.public_id=p_target_public_id;
 if v_target is null then raise exception 'Usuário não encontrado.';end if;
 select coalesce(jsonb_agg(jsonb_build_object('action_type',a.action_type,'reason',a.reason,'is_permanent',a.is_permanent,'expires_at',a.expires_at,'revoked_at',a.revoked_at,'created_at',a.created_at) order by a.created_at desc),'[]'::jsonb) into v_actions from (select action_type,reason,is_permanent,expires_at,revoked_at,created_at from public.user_moderation_actions where target_user_id=v_target order by created_at desc limit 20)a;
 return jsonb_build_object('profile',v_profile,'moderation_actions',v_actions);
end;$$;
revoke all on function public.admin_get_user_details(bigint) from public,anon;
grant execute on function public.admin_get_user_details(bigint) to authenticated;
revoke all on function public.moderator_set_user_moderation(bigint,text,text) from public,anon,authenticated;
create or replace function public.moderator_set_user_moderation(p_target_public_id bigint,p_action text,p_reason text,p_expires_at timestamptz)
returns void language plpgsql security definer set search_path=''
as $$
declare v_target uuid;v_action text:=lower(btrim(coalesce(p_action,'')));v_reason text:=left(btrim(coalesce(p_reason,'')),500);
begin
 if auth.uid() is null or not private.is_moderator() or private.is_official_admin() then raise exception 'Acesso de moderação temporária negado.';end if;
 if p_target_public_id is null or p_target_public_id<=1 then raise exception 'ID público inválido ou protegido.';end if;
 if v_action not in('account_ban','lift_account_ban','posting_restriction','lift_posting_restriction')then raise exception 'Ação de moderação inválida.';end if;
 if length(v_reason)<3 then raise exception 'Informe um motivo com pelo menos três caracteres.';end if;
 if v_action not like 'lift_%' and(p_expires_at is null or p_expires_at<=now())then raise exception 'A suspensão precisa ter uma data futura de expiração.';end if;
 select id into v_target from public.profiles where public_id=p_target_public_id for update;
 if v_target is null then raise exception 'Usuário não encontrado.';end if;
 if exists(select 1 from public.user_roles where user_id=v_target)or exists(select 1 from public.profiles where id=v_target and role::text in('admin','moderator'))then raise exception 'Moderadores não podem moderar administradores ou outros moderadores.';end if;
 if v_action like 'lift_%'then
  update public.user_moderation_actions set revoked_at=now()where target_user_id=v_target and action_type=replace(v_action,'lift_','')and revoked_at is null;
  if v_action='lift_account_ban'and not exists(select 1 from public.user_moderation_actions where target_user_id=v_target and action_type='account_ban'and revoked_at is null and(is_permanent or expires_at>now()))then update public.profiles set is_active=true,updated_at=now()where id=v_target;end if;
 else
  insert into public.user_moderation_actions(target_user_id,action_type,reason,is_permanent,expires_at,created_by)values(v_target,v_action,v_reason,false,p_expires_at,auth.uid());
  if v_action='account_ban'then update public.profiles set is_active=false,updated_at=now()where id=v_target;end if;
 end if;
 insert into public.admin_audit_log(actor_id,action,target_user_id,details)values(auth.uid(),'moderator_'||v_action,v_target,jsonb_build_object('public_id',p_target_public_id,'reason',v_reason,'permanent',false,'expires_at',p_expires_at));
end;$$;
revoke all on function public.moderator_set_user_moderation(bigint,text,text,timestamptz)from public,anon;
grant execute on function public.moderator_set_user_moderation(bigint,text,text,timestamptz)to authenticated;
create or replace function public.admin_set_user_moderation(p_target_public_id bigint,p_action text,p_expires_at timestamptz default null,p_permanent boolean default false,p_reason text default '')
returns uuid language plpgsql security definer set search_path=''
as $function$
declare v_target uuid;v_action text:=lower(btrim(coalesce(p_action,'')));v_reason text:=left(btrim(coalesce(p_reason,'')),500);v_id uuid;
begin
 if auth.uid()is null or not private.is_official_admin()then raise exception 'Somente o administrador oficial pode aplicar moderação.';end if;
 if p_target_public_id is null or p_target_public_id<=0 then raise exception 'ID público inválido.';end if;
 if p_target_public_id=1 then raise exception 'O administrador principal não pode ser alvo de moderação.';end if;
 if v_action not in('account_ban','posting_restriction','lift_account_ban','lift_posting_restriction')then raise exception 'Ação de moderação inválida.';end if;
 if length(v_reason)<3 then raise exception 'Informe o motivo da moderação.';end if;
 if v_action not like 'lift_%'and not coalesce(p_permanent,false)and(p_expires_at is null or p_expires_at<=now())then raise exception 'Informe uma data futura ou selecione a opção permanente.';end if;
 select id into v_target from public.profiles where public_id=p_target_public_id for update;
 if v_target is null then raise exception 'Usuário não encontrado.';end if;
 if v_action='lift_account_ban'then
  update public.user_moderation_actions set revoked_at=now()where target_user_id=v_target and action_type='account_ban'and revoked_at is null;
  if not exists(select 1 from public.user_moderation_actions where target_user_id=v_target and action_type='account_ban'and revoked_at is null and(is_permanent or expires_at>now()))then update public.profiles set is_active=true,updated_at=now()where id=v_target;end if;
 elsif v_action='lift_posting_restriction'then update public.user_moderation_actions set revoked_at=now()where target_user_id=v_target and action_type='posting_restriction'and revoked_at is null;
 else
  insert into public.user_moderation_actions(target_user_id,action_type,reason,is_permanent,expires_at,created_by)values(v_target,v_action,v_reason,coalesce(p_permanent,false),case when coalesce(p_permanent,false)then null else p_expires_at end,auth.uid())returning id into v_id;
  if v_action='account_ban'then update public.profiles set is_active=false,updated_at=now()where id=v_target;end if;
 end if;
 insert into public.admin_audit_log(actor_id,action,target_user_id,details)values(auth.uid(),'moderation_'||v_action,v_target,jsonb_build_object('public_id',p_target_public_id,'reason',v_reason,'permanent',coalesce(p_permanent,false),'expires_at',p_expires_at));
 return coalesce(v_id,gen_random_uuid());
end;$function$;
create or replace function public.refresh_my_account_status()
returns boolean language plpgsql security definer set search_path=''
as $$
declare v_user uuid:=auth.uid();v_active_ban boolean;v_expired_account_ban boolean:=false;v_expired record;
begin
 if v_user is null then return false;end if;
 for v_expired in update public.user_moderation_actions set revoked_at=now()where target_user_id=v_user and action_type in('account_ban','posting_restriction')and revoked_at is null and not is_permanent and expires_at is not null and expires_at<=now()returning id,target_user_id,action_type,expires_at,created_by
 loop
  if v_expired.action_type='account_ban'then v_expired_account_ban:=true;end if;
  insert into public.admin_audit_log(actor_id,action,target_user_id,details)values(coalesce(v_expired.created_by,v_user),'moderation_auto_expired',v_expired.target_user_id,jsonb_build_object('moderation_action_id',v_expired.id,'action_type',v_expired.action_type,'expires_at',v_expired.expires_at,'automatic',true));
 end loop;
 select exists(select 1 from public.user_moderation_actions where target_user_id=v_user and action_type='account_ban'and revoked_at is null and(is_permanent or expires_at>now()))into v_active_ban;
 if not v_active_ban and v_expired_account_ban then update public.profiles set is_active=true,updated_at=now()where id=v_user;end if;
 return not v_active_ban;
end;$$;
revoke all on function public.refresh_my_account_status()from public,anon;
grant execute on function public.refresh_my_account_status()to authenticated;
