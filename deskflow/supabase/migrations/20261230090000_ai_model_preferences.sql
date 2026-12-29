begin;

alter table public.user_preferences
  add column if not exists default_ai_model text;

alter table public.ai_conversations
  add column if not exists model text;

comment on column public.user_preferences.default_ai_model is
  'Default OpenRouter model for newly created conversations; model ids only, no secrets.';
comment on column public.ai_conversations.model is
  'OpenRouter model id pinned to this conversation.';

commit;
