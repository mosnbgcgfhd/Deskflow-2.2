-- Additive only: retain existing conversations and permissions.
alter table public.ai_conversations
  add column if not exists model text;

comment on column public.ai_conversations.model is
  'OpenRouter model id pinned to this conversation; null uses the configured default.';
