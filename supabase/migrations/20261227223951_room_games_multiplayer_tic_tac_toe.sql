create table if not exists public.room_games (
  id uuid primary key default gen_random_uuid(),
  room_id uuid not null references public.rooms(id) on delete cascade,
  game_type text not null check (game_type in ('uno','ludo','domino','checkers','chess','tic_tac_toe','memory')),
  status text not null default 'waiting' check (status in ('waiting','in_progress','completed','abandoned')),
  host_id uuid not null references public.profiles(id) on delete cascade,
  max_players integer not null check (max_players between 1 and 6),
  state jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create table if not exists public.room_game_players (
  game_id uuid not null references public.room_games(id) on delete cascade,
  user_id uuid not null references public.profiles(id) on delete cascade,
  seat integer not null check (seat between 1 and 6),
  joined_at timestamptz not null default now(),
  primary key (game_id,user_id),
  unique (game_id,seat)
);
create index if not exists room_games_room_status_idx on public.room_games(room_id,status,created_at desc);
create index if not exists room_game_players_game_idx on public.room_game_players(game_id,seat);
alter table public.room_games enable row level security;
alter table public.room_game_players enable row level security;
drop policy if exists "room members can read room games" on public.room_games;
create policy "room members can read room games" on public.room_games for select to authenticated
using (exists(select 1 from public.room_members rm where rm.room_id=room_games.room_id and rm.user_id=(select auth.uid()) and rm.left_at is null));
drop policy if exists "room members can read game players" on public.room_game_players;
create policy "room members can read game players" on public.room_game_players for select to authenticated
using (exists(select 1 from public.room_games g join public.room_members rm on rm.room_id=g.room_id
  where g.id=room_game_players.game_id and rm.user_id=(select auth.uid()) and rm.left_at is null));
grant select on public.room_games,public.room_game_players to authenticated;
revoke insert,update,delete on public.room_games,public.room_game_players from anon,authenticated;

create or replace function public.create_room_game(p_room_id uuid,p_game_type text)
returns uuid language plpgsql security definer set search_path=public,pg_temp as $$
declare v_uid uuid:=auth.uid(); v_game_id uuid; v_max integer; v_state jsonb:='{}'::jsonb;
begin
 if v_uid is null then raise exception 'É necessário entrar na conta.'; end if;
 if p_game_type not in ('uno','ludo','domino','checkers','chess','tic_tac_toe','memory') then raise exception 'Jogo inválido.'; end if;
 if not exists(select 1 from public.room_members where room_id=p_room_id and user_id=v_uid and left_at is null) then
   raise exception 'Entre na sala antes de criar uma partida.';
 end if;
 v_max:=case p_game_type when 'uno' then 6 when 'ludo' then 4 when 'domino' then 4
   when 'checkers' then 2 when 'chess' then 2 when 'tic_tac_toe' then 2 when 'memory' then 6 else 2 end;
 if p_game_type='tic_tac_toe' then
   v_state:=jsonb_build_object('board',jsonb_build_array(null,null,null,null,null,null,null,null,null),
     'next_user',v_uid,'winner',null,'draw',false);
 end if;
 insert into public.room_games(room_id,game_type,host_id,max_players,state)
 values(p_room_id,p_game_type,v_uid,v_max,v_state) returning id into v_game_id;
 insert into public.room_game_players(game_id,user_id,seat) values(v_game_id,v_uid,1);
 return v_game_id;
end $$;

create or replace function public.join_room_game(p_game_id uuid)
returns void language plpgsql security definer set search_path=public,pg_temp as $$
declare v_uid uuid:=auth.uid(); v_game public.room_games%rowtype; v_count integer; v_seat integer;
begin
 if v_uid is null then raise exception 'É necessário entrar na conta.'; end if;
 select * into v_game from public.room_games where id=p_game_id for update;
 if not found then raise exception 'Partida não encontrada.'; end if;
 if not exists(select 1 from public.room_members where room_id=v_game.room_id and user_id=v_uid and left_at is null) then
   raise exception 'Você precisa estar na sala para jogar.';
 end if;
 if exists(select 1 from public.room_game_players where game_id=p_game_id and user_id=v_uid) then return; end if;
 if v_game.status<>'waiting' then raise exception 'Esta partida já começou ou terminou.'; end if;
 select count(*) into v_count from public.room_game_players where game_id=p_game_id;
 if v_count>=v_game.max_players then raise exception 'A partida está cheia.'; end if;
 select coalesce(min(s),1) into v_seat from generate_series(1,v_game.max_players) s
 where not exists(select 1 from public.room_game_players p where p.game_id=p_game_id and p.seat=s);
 insert into public.room_game_players(game_id,user_id,seat) values(p_game_id,v_uid,v_seat);
 select count(*) into v_count from public.room_game_players where game_id=p_game_id;
 if v_game.game_type='tic_tac_toe' and v_count=2 then
   update public.room_games set status='in_progress',updated_at=now() where id=p_game_id;
 end if;
end $$;

create or replace function public.leave_room_game(p_game_id uuid)
returns void language plpgsql security definer set search_path=public,pg_temp as $$
declare v_uid uuid:=auth.uid(); v_host uuid;
begin
 if v_uid is null then raise exception 'É necessário entrar na conta.'; end if;
 select host_id into v_host from public.room_games where id=p_game_id for update;
 if not found then return; end if;
 delete from public.room_game_players where game_id=p_game_id and user_id=v_uid;
 if v_host=v_uid then update public.room_games set status='abandoned',updated_at=now() where id=p_game_id and status<>'completed'; end if;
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
 if not exists(select 1 from public.room_game_players where game_id=p_game_id and user_id=v_uid) then raise exception 'Você não participa desta partida.'; end if;
 if v_game.state->>'next_user'<>v_uid::text then raise exception 'Ainda não é sua vez.'; end if;
 v_board:=v_game.state->'board';
 if v_board->p_cell is not null and v_board->p_cell<>'null'::jsonb then raise exception 'Esta casa já está ocupada.'; end if;
 select case seat when 1 then 'X' else 'O' end into v_mark from public.room_game_players where game_id=p_game_id and user_id=v_uid;
 v_board:=jsonb_set(v_board,array[p_cell::text],to_jsonb(v_mark),false);
 foreach v_line slice 1 in array v_lines loop
   if v_board->v_line[1]=to_jsonb(v_mark) and v_board->v_line[2]=to_jsonb(v_mark) and v_board->v_line[3]=to_jsonb(v_mark) then v_winner:=v_mark; end if;
 end loop;
 select count(*) into v_count from jsonb_array_elements(v_board) e where e='null'::jsonb;
 v_draw:=v_count=0 and v_winner is null;
 update public.room_games set state=jsonb_build_object('board',v_board,
   'next_user',case when v_winner is null and not v_draw then
     (select user_id from public.room_game_players where game_id=p_game_id and user_id<>v_uid limit 1)::text else null end,
   'winner',v_winner,'draw',v_draw),
   status=case when v_winner is not null or v_draw then 'completed' else 'in_progress' end,updated_at=now()
 where id=p_game_id;
 return (select state from public.room_games where id=p_game_id);
end $$;
revoke all on function public.create_room_game(uuid,text) from public,anon;
revoke all on function public.join_room_game(uuid) from public,anon;
revoke all on function public.leave_room_game(uuid) from public,anon;
revoke all on function public.play_tic_tac_toe(uuid,integer) from public,anon;
grant execute on function public.create_room_game(uuid,text) to authenticated;
grant execute on function public.join_room_game(uuid) to authenticated;
grant execute on function public.leave_room_game(uuid) to authenticated;
grant execute on function public.play_tic_tac_toe(uuid,integer) to authenticated;
do $$ begin
 if exists(select 1 from pg_publication where pubname='supabase_realtime') then
  if not exists(select 1 from pg_publication_tables where pubname='supabase_realtime' and schemaname='public' and tablename='room_games') then alter publication supabase_realtime add table public.room_games; end if;
  if not exists(select 1 from pg_publication_tables where pubname='supabase_realtime' and schemaname='public' and tablename='room_game_players') then alter publication supabase_realtime add table public.room_game_players; end if;
 end if;
end $$;