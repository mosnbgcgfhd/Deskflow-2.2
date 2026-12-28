begin;

alter table public.user_preferences
  add column if not exists notification_preferences jsonb not null
  default '{"task_updates":true,"project_updates":true,"team_updates":true,"ai_updates":true}'::jsonb;

comment on column public.user_preferences.notification_preferences
  is 'Per-user in-app notification category preferences.';

commit;
