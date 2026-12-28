-- Allow authorized organization managers to revoke/rollback their own tenant's invites.
begin;
drop policy if exists invites_delete_org on public.invites;
create policy invites_delete_org
on public.invites
for delete
to authenticated
using (
  organization_id = (select public.current_org_id())
  and (select public.get_user_role()) in ('admin', 'manager')
);
commit;
