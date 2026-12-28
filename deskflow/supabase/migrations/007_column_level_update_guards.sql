-- Restrict employee task updates and notification recipient updates.
begin;

create or replace function public.guard_employee_task_update()
returns trigger
language plpgsql
set search_path = public, pg_temp
as $$
begin
  if auth.role() = 'authenticated'
     and (select public.get_user_role()) = 'employee'
     and (to_jsonb(new) - 'status' - 'updated_at')
         is distinct from (to_jsonb(old) - 'status' - 'updated_at') then
    raise exception 'Employees may only change the status of tasks assigned to them'
      using errcode = '42501';
  end if;
  return new;
end;
$$;
revoke all on function public.guard_employee_task_update() from public, anon, authenticated;
drop trigger if exists trg_tasks_guard_employee_update on public.tasks;
create trigger trg_tasks_guard_employee_update
before update on public.tasks
for each row execute function public.guard_employee_task_update();

create or replace function public.guard_notification_read_update()
returns trigger
language plpgsql
set search_path = public, pg_temp
as $$
begin
  if auth.role() = 'authenticated'
     and (to_jsonb(new) - 'read')
         is distinct from (to_jsonb(old) - 'read') then
    raise exception 'Recipients may only mark notifications as read'
      using errcode = '42501';
  end if;
  return new;
end;
$$;
revoke all on function public.guard_notification_read_update() from public, anon, authenticated;
drop trigger if exists trg_notifications_guard_read_update on public.notifications;
create trigger trg_notifications_guard_read_update
before update on public.notifications
for each row execute function public.guard_notification_read_update();

commit;
