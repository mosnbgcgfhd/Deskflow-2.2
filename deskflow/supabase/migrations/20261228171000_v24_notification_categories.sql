begin;
alter table public.notifications
  add column if not exists category text not null default 'task_updates';

create or replace function public.apply_notification_preferences()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  prefs jsonb;
  enabled_value boolean;
begin
  select notification_preferences into prefs
  from public.user_preferences
  where user_id = new.recipient_id;

  if prefs is not null
     and prefs ? new.category
     and jsonb_typeof(prefs -> new.category) = 'boolean' then
    enabled_value := (prefs ->> new.category)::boolean;
    if not enabled_value then return null; end if;
  end if;
  return new;
end;
$$;

drop trigger if exists trg_notifications_respect_preferences on public.notifications;
create trigger trg_notifications_respect_preferences
before insert on public.notifications
for each row execute function public.apply_notification_preferences();
commit;
