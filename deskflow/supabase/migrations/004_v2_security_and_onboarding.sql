-- =========================================================
-- DeskFlow V2.1 — RPC onboarding + tenant relationship hardening
-- Additive and safe to re-run. Existing business data is preserved.
-- =========================================================

begin;

-- Ensure private storage bucket remains private.
insert into storage.buckets (id, name, public)
values ('documents', 'documents', false)
on conflict (id) do update set public = false;

alter function public.set_updated_at() set search_path = public, pg_temp;

-- Keep both helper names available across V1/V2 deployments.
create or replace function public.get_user_role()
returns public.user_role
language sql
stable
security definer
set search_path = public, pg_temp
as $$
  select role from public.profiles where id = auth.uid();
$$;

revoke all on function public.get_user_role() from public, anon;
grant execute on function public.get_user_role() to authenticated;

create or replace function public.current_role()
returns public.user_role
language sql
stable
security definer
set search_path = public, pg_temp
as $$
  select public.get_user_role();
$$;

revoke all on function public.current_role() from public, anon;
grant execute on function public.current_role() to authenticated;

-- Atomic first-organization creation.
create or replace function public.create_organization_with_admin(
  p_org_name text,
  p_full_name text
)
returns uuid
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_user_id uuid := auth.uid();
  v_org_id uuid;
begin
  if v_user_id is null then
    raise exception 'Authentication required' using errcode = '28000';
  end if;

  if nullif(trim(p_org_name), '') is null
     or nullif(trim(p_full_name), '') is null then
    raise exception 'Company name and full name are required'
      using errcode = '22023';
  end if;

  if exists (
    select 1 from public.profiles where id = v_user_id
  ) then
    raise exception 'This user already belongs to an organization'
      using errcode = '23505';
  end if;

  insert into public.organizations (name, created_by)
  values (trim(p_org_name), v_user_id)
  returning id into v_org_id;

  insert into public.profiles (id, organization_id, full_name, role, presence)
  values (v_user_id, v_org_id, trim(p_full_name), 'admin', 'online');

  return v_org_id;
end;
$$;

revoke all on function public.create_organization_with_admin(text, text)
  from public, anon;
grant execute on function public.create_organization_with_admin(text, text)
  to authenticated;

-- Accept exactly one active invitation for the authenticated email.
-- The organization and role always come from the locked invite row.
create or replace function public.accept_organization_invite(p_full_name text)
returns uuid
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_user_id uuid := auth.uid();
  v_email text := lower(trim(coalesce(auth.jwt() ->> 'email', '')));
  v_invite public.invites%rowtype;
  v_invite_count integer;
begin
  if v_user_id is null or v_email = '' then
    raise exception 'Authenticated email required' using errcode = '28000';
  end if;

  if nullif(trim(p_full_name), '') is null then
    raise exception 'Full name is required' using errcode = '22023';
  end if;

  if exists (select 1 from public.profiles where id = v_user_id) then
    raise exception 'This user already belongs to an organization'
      using errcode = '23505';
  end if;

  select count(*) into v_invite_count
  from public.invites
  where lower(email) = v_email
    and expires_at > now();

  if v_invite_count = 0 then
    raise exception 'No valid invitation found for this email'
      using errcode = 'P0002';
  elsif v_invite_count > 1 then
    raise exception 'Multiple active invitations found for this email; contact an administrator'
      using errcode = '21000';
  end if;

  select *
    into v_invite
  from public.invites
  where lower(email) = v_email
    and expires_at > now()
  order by created_at desc
  limit 1
  for update;

  if not found then
    raise exception 'Invitation is no longer available'
      using errcode = 'P0002';
  end if;

  insert into public.profiles (id, organization_id, full_name, role, presence)
  values (
    v_user_id,
    v_invite.organization_id,
    trim(p_full_name),
    v_invite.role,
    'online'
  );

  delete from public.invites where id = v_invite.id;

  return v_invite.organization_id;
end;
$$;

revoke all on function public.accept_organization_invite(text)
  from public, anon;
grant execute on function public.accept_organization_invite(text)
  to authenticated;

-- Invite access: only admins/managers of the tenant see the tenant queue;
-- invitees see only rows addressed to their authenticated JWT email.
drop policy if exists invites_admin_insert on public.invites;
drop policy if exists invites_admin_delete on public.invites;
drop policy if exists invites_select_relevant on public.invites;
drop policy if exists invites_select_org on public.invites;
create policy invites_select_org
on public.invites
for select
to authenticated
using (
  organization_id = (select public.current_org_id())
  and (select public.get_user_role()) in ('admin', 'manager')
);

drop policy if exists invites_select_invitee on public.invites;
create policy invites_select_invitee
on public.invites
for select
to authenticated
using (
  lower(email) = lower(coalesce((select auth.jwt() ->> 'email'), ''))
);

drop policy if exists invites_delete_org on public.invites;
create policy invites_delete_org
on public.invites
for delete
to authenticated
using (
  organization_id = (select public.current_org_id())
  and (select public.get_user_role()) in ('admin', 'manager')
);

drop policy if exists invites_delete_invitee on public.invites;
create policy invites_delete_invitee
on public.invites
for delete
to authenticated
using (
  lower(email) = lower(coalesce((select auth.jwt() ->> 'email'), ''))
);

drop policy if exists invites_insert on public.invites;
create policy invites_insert
on public.invites
for insert
to authenticated
with check (
  organization_id = (select public.current_org_id())
  and (select public.get_user_role()) in ('admin', 'manager')
  and invited_by = (select auth.uid())
  and role in ('manager', 'employee')
  and expires_at > now()
);

-- A profile may only be created through the invite's organization + role.
drop policy if exists profiles_invite_bootstrap on public.profiles;
create policy profiles_invite_bootstrap
on public.profiles
for insert
to authenticated
with check (
  id = (select auth.uid())
  and exists (
    select 1
    from public.invites i
    where i.organization_id = profiles.organization_id
      and i.role = profiles.role
      and lower(i.email) = lower(coalesce((select auth.jwt() ->> 'email'), ''))
      and i.expires_at > now()
  )
);

-- Project membership cannot connect people from different tenants.
drop policy if exists project_members_write on public.project_members;
create policy project_members_write
on public.project_members
for all
to authenticated
using (
  (select public.get_user_role()) in ('admin', 'manager')
  and exists (
    select 1
    from public.projects p
    join public.profiles member_profile
      on member_profile.id = project_members.profile_id
     and member_profile.organization_id = p.organization_id
    where p.id = project_members.project_id
      and p.organization_id = (select public.current_org_id())
  )
)
with check (
  (select public.get_user_role()) in ('admin', 'manager')
  and exists (
    select 1
    from public.projects p
    join public.profiles member_profile
      on member_profile.id = project_members.profile_id
     and member_profile.organization_id = p.organization_id
    where p.id = project_members.project_id
      and p.organization_id = (select public.current_org_id())
  )
);

-- Task rows must reference a project and assignee in the same tenant.
drop policy if exists tasks_write_privileged on public.tasks;
create policy tasks_write_privileged
on public.tasks
for all
to authenticated
using (
  organization_id = (select public.current_org_id())
  and (select public.get_user_role()) in ('admin', 'manager')
  and exists (
    select 1 from public.projects p
    where p.id = tasks.project_id
      and p.organization_id = tasks.organization_id
  )
)
with check (
  organization_id = (select public.current_org_id())
  and (select public.get_user_role()) in ('admin', 'manager')
  and exists (
    select 1 from public.projects p
    where p.id = tasks.project_id
      and p.organization_id = tasks.organization_id
  )
  and (
    assigned_to is null
    or exists (
      select 1 from public.profiles member_profile
      where member_profile.id = tasks.assigned_to
        and member_profile.organization_id = tasks.organization_id
    )
  )
);

drop policy if exists tasks_update_own on public.tasks;
create policy tasks_update_own
on public.tasks
for update
to authenticated
using (
  organization_id = (select public.current_org_id())
  and assigned_to = (select auth.uid())
  and exists (
    select 1 from public.projects p
    where p.id = tasks.project_id
      and p.organization_id = tasks.organization_id
  )
)
with check (
  organization_id = (select public.current_org_id())
  and assigned_to = (select auth.uid())
  and exists (
    select 1 from public.projects p
    where p.id = tasks.project_id
      and p.organization_id = tasks.organization_id
  )
);

-- Document metadata must point to a project in the same tenant.
drop policy if exists documents_insert on public.documents;
create policy documents_insert
on public.documents
for insert
to authenticated
with check (
  organization_id = (select public.current_org_id())
  and uploaded_by = (select auth.uid())
  and exists (
    select 1 from public.projects p
    where p.id = documents.project_id
      and p.organization_id = documents.organization_id
  )
);

drop policy if exists documents_select on public.documents;
create policy documents_select
on public.documents
for select
to authenticated
using (
  organization_id = (select public.current_org_id())
  and exists (
    select 1 from public.projects p
    where p.id = documents.project_id
      and p.organization_id = documents.organization_id
  )
);

drop policy if exists documents_delete on public.documents;
create policy documents_delete
on public.documents
for delete
to authenticated
using (
  organization_id = (select public.current_org_id())
  and exists (
    select 1 from public.projects p
    where p.id = documents.project_id
      and p.organization_id = documents.organization_id
  )
  and (
    (select public.get_user_role()) in ('admin', 'manager')
    or uploaded_by = (select auth.uid())
  )
);

-- Storage objects are valid only when their path's organization and
-- project both belong to the authenticated user's tenant.
drop policy if exists documents_bucket_select on storage.objects;
drop policy if exists documents_bucket_insert on storage.objects;
drop policy if exists documents_bucket_delete on storage.objects;
drop policy if exists documents_storage_select on storage.objects;
drop policy if exists documents_storage_insert on storage.objects;
drop policy if exists documents_storage_delete on storage.objects;

create policy documents_storage_select
on storage.objects
for select
to authenticated
using (
  bucket_id = 'documents'
  and exists (
    select 1
    from public.profiles me
    join public.projects pr
      on pr.id::text = (storage.foldername(objects.name))[2]
     and pr.organization_id = me.organization_id
    where me.id = (select auth.uid())
      and (storage.foldername(objects.name))[1] = me.organization_id::text
  )
);

create policy documents_storage_insert
on storage.objects
for insert
to authenticated
with check (
  bucket_id = 'documents'
  and exists (
    select 1
    from public.profiles me
    join public.projects pr
      on pr.id::text = (storage.foldername(objects.name))[2]
     and pr.organization_id = me.organization_id
    where me.id = (select auth.uid())
      and (storage.foldername(objects.name))[1] = me.organization_id::text
  )
);

create policy documents_storage_delete
on storage.objects
for delete
to authenticated
using (
  bucket_id = 'documents'
  and exists (
    select 1
    from public.profiles me
    join public.projects pr
      on pr.id::text = (storage.foldername(objects.name))[2]
     and pr.organization_id = me.organization_id
    where me.id = (select auth.uid())
      and (storage.foldername(objects.name))[1] = me.organization_id::text
      and (
        me.role in ('admin', 'manager')
        or owner_id = (select auth.uid()::text)
        or owner = (select auth.uid())
      )
  )
);

-- Activity rows must identify the real caller and belong to their tenant.
drop policy if exists activity_insert on public.activity_log;
create policy activity_insert
on public.activity_log
for insert
to authenticated
with check (
  organization_id = (select public.current_org_id())
  and actor_id = (select auth.uid())
);

-- Notification recipients must be members of the same tenant.
drop policy if exists notifications_insert on public.notifications;
create policy notifications_insert
on public.notifications
for insert
to authenticated
with check (
  organization_id = (select public.current_org_id())
  and exists (
    select 1 from public.profiles recipient
    where recipient.id = notifications.recipient_id
      and recipient.organization_id = notifications.organization_id
  )
);

commit;
