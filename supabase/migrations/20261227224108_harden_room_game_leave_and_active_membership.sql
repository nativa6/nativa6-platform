create or replace function public.leave_room_game(p_game_id uuid)
returns void language plpgsql security definer set search_path=public,pg_temp as $$
declare v_uid uuid:=auth.uid(); v_host uuid; v_status text;
begin
 if v_uid is null then raise exception 'É necessário entrar na conta.'; end if;
 select host_id,status into v_host,v_status from public.room_games where id=p_game_id for update;
 if not found then return; end if;
 delete from public.room_game_players where game_id=p_game_id and user_id=v_uid;
 if v_host=v_uid or v_status='in_progress' then
   update public.room_games set status='abandoned',updated_at=now() where id=p_game_id and status<>'completed';
 end if;
end $$;
create or replace function public.play_tic_tac_toe(p_game_id uuid,p_cell integer)
returns jsonb language plpgsql security definer set search_path=public,pg_temp as $$
declare
 v_uid uuid:=auth.uid(); v_game public.room_games%rowtype; v_board jsonb; v_mark text;
 v_winner text:=null; v_draw boolean:=false; v_count integer;
 v_lines integer[][]:=array[array[0,1,2],array[3,4,5],array[6,7,8],array[0,3,6],array[1,4,7],array[2,5,8],array[0,4,8],array[2,4,6]];
 v_line integer[];
begin
 if v_uid is null then raise exception 'É necessário entrar na conta.'; end if;
 if p_cell<0 or p_cell>8 then raise exception 'Casa inválida.'; end if;
 select * into v_game from public.room_games where id=p_game_id for update;
 if not found or v_game.game_type<>'tic_tac_toe' then raise exception 'Partida inválida.'; end if;
 if v_game.status<>'in_progress' then raise exception 'A partida não está em andamento.'; end if;
 if not exists(select 1 from public.room_members where room_id=v_game.room_id and user_id=v_uid and left_at is null) then raise exception 'Você não está mais na sala.'; end if;
 if not exists(select 1 from public.room_game_players where game_id=p_game_id and user_id=v_uid) then raise exception 'Você não participa desta partida.'; end if;
 if v_game.state->>'next_user'<>v_uid::text then raise exception 'Ainda não é sua vez.'; end if;
 v_board:=v_game.state->'board';
 if v_board->p_cell is not null and v_board->p_cell<>'null'::jsonb then raise exception 'Esta casa já está ocupada.'; end if;
 select case seat when 1 then 'X' else 'O' end into v_mark from public.room_game_players where game_id=p_game_id and user_id=v_uid;
 v_board:=jsonb_set(v_board,array[p_cell::text],to_jsonb(v_mark),false);
 foreach v_line slice 1 in array v_lines loop
   if v_board->v_line[1]=to_jsonb(v_mark) and v_board->v_line[2]=to_jsonb(v_mark) and v_board->v_line[3]=to_jsonb(v_mark) then v_winner:=v_mark; end if;
 end loop;
 select count(*) into v_count from jsonb_array_elements(v_board) as cell(value) where cell.value='null'::jsonb;
 v_draw:=v_count=0 and v_winner is null;
 update public.room_games set state=jsonb_build_object('board',v_board,
   'next_user',case when v_winner is null and not v_draw then
     (select user_id from public.room_game_players where game_id=p_game_id and user_id<>v_uid limit 1)::text else null end,
   'winner',v_winner,'draw',v_draw),
   status=case when v_winner is not null or v_draw then 'completed' else 'in_progress' end,updated_at=now()
 where id=p_game_id;
 return (select state from public.room_games where id=p_game_id);
end $$;
revoke all on function public.leave_room_game(uuid) from public,anon;
revoke all on function public.play_tic_tac_toe(uuid,integer) from public,anon;
grant execute on function public.leave_room_game(uuid) to authenticated;
grant execute on function public.play_tic_tac_toe(uuid,integer) to authenticated;