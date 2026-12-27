-- Internal notification triggers. Function EXECUTE is revoked from API roles.
create or replace function public.notify_conversation_message()
returns trigger language plpgsql security definer set search_path=''
as $$
begin
 insert into public.notifications(user_id,actor_id,kind,entity_id,title,body)
 select cm.user_id,new.sender_id,'message',new.conversation_id,'Nova mensagem','Você recebeu uma mensagem privada.'
 from public.conversation_members cm where cm.conversation_id=new.conversation_id and cm.user_id<>new.sender_id
 and not exists(select 1 from public.user_settings s where s.user_id=cm.user_id and s.allow_messages='nobody');
 return new;
end $$;
revoke all on function public.notify_conversation_message() from public,anon,authenticated;
drop trigger if exists conversation_message_notification on public.conversation_messages;
create trigger conversation_message_notification after insert on public.conversation_messages
for each row execute function public.notify_conversation_message();

create or replace function public.notify_post_comment()
returns trigger language plpgsql security definer set search_path=''
as $$
declare v_author uuid;
begin
 select author_id into v_author from public.posts where id=new.post_id;
 if v_author is not null and v_author<>new.user_id then
  insert into public.notifications(user_id,actor_id,kind,entity_id,title,body)
  values(v_author,new.user_id,'comment',new.post_id,'Novo comentário','Alguém comentou sua publicação.');
 end if;
 return new;
end $$;
revoke all on function public.notify_post_comment() from public,anon,authenticated;
drop trigger if exists post_comment_notification on public.post_comments;
create trigger post_comment_notification after insert on public.post_comments
for each row execute function public.notify_post_comment();

create or replace function public.notify_post_like()
returns trigger language plpgsql security definer set search_path=''
as $$
declare v_author uuid;
begin
 select author_id into v_author from public.posts where id=new.post_id;
 if v_author is not null and v_author<>new.user_id then
  insert into public.notifications(user_id,actor_id,kind,entity_id,title,body)
  values(v_author,new.user_id,'like',new.post_id,'Nova curtida','Alguém curtiu sua publicação.');
 end if;
 return new;
end $$;
revoke all on function public.notify_post_like() from public,anon,authenticated;
drop trigger if exists post_like_notification on public.post_likes;
create trigger post_like_notification after insert on public.post_likes
for each row execute function public.notify_post_like();
