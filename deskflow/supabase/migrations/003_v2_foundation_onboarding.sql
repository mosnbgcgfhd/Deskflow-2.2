-- DeskFlow V2 Foundation: atomic tenant onboarding and invitations.
-- Additive migration: existing organizations, profiles, projects and tasks are preserved.

create table if not exists public.invites (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null references public.organizations(id) on delete cascade,
  email text not null,
  full_name text not null,
  role public.user_role not null default 'employee',
  invited_by uuid not null references public.profiles(id),
  created_at timestamptz not null default now(),
  expires_at timestamptz not null default (now() + interval '14 days'),
  constraint invites_role_allowed check (role in ('manager', 'employee'))
);

create unique index if not exists invites_org_email_unique
  on public.invites (organization_id, lower(email));
create index if not exists invites_email_lookup on public.invites (lower(email));

alter table public.invites enable row level security;

-- Compatibility with deployments that expose get_user_role() only.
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

drop policy if exists invites_admin_insert on public.invites;
create policy invites_admin_insert on public.invites
  for insert with check (
    organization_id = public.current_org_id()
    and public.current_role() = 'admin'
    and invited_by = auth.uid()
  );

drop policy if exists invites_admin_delete on public.invites;
create policy invites_admin_delete on public.invites
  for delete using (
    organization_id = public.current_org_id()
    and public.current_role() = 'admin'
  );

drop policy if exists invites_select_relevant on public.invites;
create policy invites_select_relevant on public.invites
  for select using (
    (organization_id = public.current_org_id() and public.current_role() = 'admin')
    or lower(email) = lower(coalesce(auth.jwt() ->> 'email', ''))
  );

-- The first authenticated user can create a tenant without weakening table RLS.
create or replace function public.create_organization_with_admin(
  p_org_name text,
  p_full_name text
) returns uuid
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
  if nullif(trim(p_org_name), '') is null or nullif(trim(p_full_name), '') is null then
    raise exception 'Company name and full name are required' using errcode = '22023';
  end if;
  if exists (select 1 from public.profiles where id = v_user_id) then
    raise exception 'This user already belongs to an organization' using errcode = '23505';
  end if;

  insert into public.organizations (name, created_by)
  values (trim(p_org_name), v_user_id)
  returning id into v_org_id;

  insert into public.profiles (id, organization_id, full_name, role)
  values (v_user_id, v_org_id, trim(p_full_name), 'admin');

  return v_org_id;
end;
$$;

revoke all on function public.create_organization_with_admin(text, text) from public;
grant execute on function public.create_organization_with_admin(text, text) to authenticated;

-- Accept an invitation atomically. The caller cannot choose their organization or role.
create or replace function public.accept_organization_invite(p_full_name text)
returns uuid
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_user_id uuid := auth.uid();
  v_email text := lower(coalesce(auth.jwt() ->> 'email', ''));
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
    raise exception 'This user already belongs to an organization' using errcode = '23505';
  end if;

  select count(*) into v_invite_count
  from public.invites
  where lower(email) = v_email and expires_at > now();

  if v_invite_count = 0 then
    raise exception 'No valid invitation found for this email' using errcode = 'P0002';
  elsif v_invite_count > 1 then
    raise exception 'Multiple invitations found; ask an administrator to resolve them' using errcode = '21000';
  end if;

  select * into v_invite
  from public.invites
  where lower(email) = v_email and expires_at > now()
  order by created_at desc
  limit 1
  for update;

  if not found then
    raise exception 'No valid invitation found for this email' using errcode = 'P0002';
  end if;

  insert into public.profiles (id, organization_id, full_name, role)
  values (v_user_id, v_invite.organization_id, trim(p_full_name), v_invite.role);

  delete from public.invites where id = v_invite.id;
  return v_invite.organization_id;
end;
$$;

revoke all on function public.accept_organization_invite(text) from public;
grant execute on function public.accept_organization_invite(text) to authenticated;
