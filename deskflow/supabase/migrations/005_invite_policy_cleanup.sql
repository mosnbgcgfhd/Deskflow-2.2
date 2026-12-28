-- Remove redundant V1/V2 invitation policies left by older deployments.
begin;
drop policy if exists invites_admin_insert on public.invites;
drop policy if exists invites_admin_delete on public.invites;
drop policy if exists invites_select_relevant on public.invites;
alter function public.set_updated_at() set search_path = public, pg_temp;
insert into storage.buckets (id, name, public)
values ('documents', 'documents', false)
on conflict (id) do update set public = false;
commit;
