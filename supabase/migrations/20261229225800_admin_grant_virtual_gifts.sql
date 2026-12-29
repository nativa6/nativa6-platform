create or replace function public.admin_grant_virtual_gift(p_target_public_id bigint,p_gift_id uuid,p_quantity integer default 1)
returns boolean language plpgsql security definer set search_path = '' as $$
declare v_target uuid; v_name text;
begin
 if auth.uid() is null or not private.is_official_admin() then raise exception 'Somente o administrador oficial pode enviar presentes.'; end if;
 if p_quantity is null or p_quantity<1 or p_quantity>100 then raise exception 'Quantidade inválida.'; end if;
 select id into v_target from public.profiles where public_id=p_target_public_id and is_active=true;
 if v_target is null then raise exception 'Usuário ativo não encontrado.'; end if;
 select name into v_name from public.gift_catalog where id=p_gift_id and is_active=true;
 if v_name is null then raise exception 'Presente não encontrado.'; end if;
 insert into public.user_inventory(user_id,gift_id,quantity) values(v_target,p_gift_id,p_quantity)
 on conflict(user_id,gift_id) do update set quantity=public.user_inventory.quantity+excluded.quantity,updated_at=now();
 insert into public.admin_audit_log(actor_id,action,target_user_id,details)
 values(auth.uid(),'virtual_gift_granted',v_target,jsonb_build_object('public_id',p_target_public_id,'gift_id',p_gift_id,'gift_name',v_name,'quantity',p_quantity));
 return true;
end; $$;
revoke all on function public.admin_grant_virtual_gift(bigint,uuid,integer) from public,anon;
grant execute on function public.admin_grant_virtual_gift(bigint,uuid,integer) to authenticated;