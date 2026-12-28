begin;

create table if not exists public.user_preferences (
  user_id uuid primary key references auth.users(id) on delete cascade,
  organization_id uuid not null references public.organizations(id) on delete cascade,
  language text not null default 'ar' check (language in ('ar','en')),
  theme text not null default 'system' check (theme in ('system','light','dark')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

alter table public.user_preferences enable row level security;
revoke all on public.user_preferences from anon, public;
grant select, insert, update on public.user_preferences to authenticated;

drop policy if exists user_preferences_select_own on public.user_preferences;
create policy user_preferences_select_own on public.user_preferences
  for select to authenticated
  using (user_id = (select auth.uid()) and organization_id = (select public.current_org_id()));

drop policy if exists user_preferences_insert_own on public.user_preferences;
create policy user_preferences_insert_own on public.user_preferences
  for insert to authenticated
  with check (user_id = (select auth.uid()) and organization_id = (select public.current_org_id()));

drop policy if exists user_preferences_update_own on public.user_preferences;
create policy user_preferences_update_own on public.user_preferences
  for update to authenticated
  using (user_id = (select auth.uid()) and organization_id = (select public.current_org_id()))
  with check (user_id = (select auth.uid()) and organization_id = (select public.current_org_id()));

drop trigger if exists trg_user_preferences_updated_at on public.user_preferences;
create trigger trg_user_preferences_updated_at
  before update on public.user_preferences
  for each row execute function public.set_updated_at();

insert into public.user_preferences (user_id, organization_id, language)
select p.id, p.organization_id, 'ar'
from public.profiles p
on conflict (user_id) do nothing;

create table if not exists public.ai_conversations (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null references public.organizations(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  title text not null default 'New conversation',
  context_type text not null default 'general'
    check (context_type in ('general','project','task')),
  context_id uuid,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists idx_ai_conversations_user_updated
  on public.ai_conversations (user_id, updated_at desc);
create index if not exists idx_ai_conversations_org
  on public.ai_conversations (organization_id);

alter table public.ai_conversations enable row level security;
revoke all on public.ai_conversations from anon, public;
grant select, delete on public.ai_conversations to authenticated;

drop policy if exists ai_conversations_select_own on public.ai_conversations;
create policy ai_conversations_select_own on public.ai_conversations
  for select to authenticated
  using (user_id = (select auth.uid()) and organization_id = (select public.current_org_id()));

drop policy if exists ai_conversations_delete_own on public.ai_conversations;
create policy ai_conversations_delete_own on public.ai_conversations
  for delete to authenticated
  using (user_id = (select auth.uid()) and organization_id = (select public.current_org_id()));

drop trigger if exists trg_ai_conversations_updated_at on public.ai_conversations;
create trigger trg_ai_conversations_updated_at
  before update on public.ai_conversations
  for each row execute function public.set_updated_at();

create table if not exists public.ai_messages (
  id uuid primary key default gen_random_uuid(),
  conversation_id uuid not null references public.ai_conversations(id) on delete cascade,
  organization_id uuid not null references public.organizations(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  role text not null check (role in ('user','assistant')),
  content text not null,
  metadata jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now()
);

create index if not exists idx_ai_messages_conversation_created
  on public.ai_messages (conversation_id, created_at asc);
create index if not exists idx_ai_messages_user_created
  on public.ai_messages (user_id, created_at desc);

alter table public.ai_messages enable row level security;
revoke all on public.ai_messages from anon, public;
grant select on public.ai_messages to authenticated;

drop policy if exists ai_messages_select_own on public.ai_messages;
create policy ai_messages_select_own on public.ai_messages
  for select to authenticated
  using (
    user_id = (select auth.uid())
    and organization_id = (select public.current_org_id())
    and exists (
      select 1 from public.ai_conversations c
      where c.id = ai_messages.conversation_id
        and c.user_id = (select auth.uid())
        and c.organization_id = (select public.current_org_id())
    )
  );

create table if not exists public.ai_usage (
  id bigint generated always as identity primary key,
  organization_id uuid not null references public.organizations(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  conversation_id uuid references public.ai_conversations(id) on delete set null,
  model text not null,
  input_tokens integer not null default 0 check (input_tokens >= 0),
  output_tokens integer not null default 0 check (output_tokens >= 0),
  total_tokens integer not null default 0 check (total_tokens >= 0),
  estimated_cost_usd numeric(12,6),
  created_at timestamptz not null default now()
);

create index if not exists idx_ai_usage_user_created
  on public.ai_usage (user_id, created_at desc);
create index if not exists idx_ai_usage_org_created
  on public.ai_usage (organization_id, created_at desc);

alter table public.ai_usage enable row level security;
revoke all on public.ai_usage from anon, public;
grant select on public.ai_usage to authenticated;

drop policy if exists ai_usage_admin_read on public.ai_usage;
create policy ai_usage_admin_read on public.ai_usage
  for select to authenticated
  using (
    organization_id = (select public.current_org_id())
    and (select public.current_role()) = 'admin'::public.user_role
  );

comment on table public.user_preferences is 'Per-user DeskFlow UI preferences; Arabic is the default language.';
comment on table public.ai_conversations is 'Private AI conversation threads scoped to the owning user and organization.';
comment on table public.ai_messages is 'AI conversation messages. Writes are performed by the authenticated Edge Function using the service role.';
comment on table public.ai_usage is 'OpenRouter token usage telemetry; no provider API key is stored here.';

commit;
