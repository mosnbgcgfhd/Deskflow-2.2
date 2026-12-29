-- Restrict invitation role assignment using the same role-assignment guard as profile updates.
-- This migration has already been applied to the connected Supabase project.
create or replace function public.can_assign_organization_role(p_role_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select private.can_assign_role(p_role_id);
$$;
revoke all on function public.can_assign_organization_role(uuid) from public,anon;
grant execute on function public.can_assign_organization_role(uuid) to authenticated;
