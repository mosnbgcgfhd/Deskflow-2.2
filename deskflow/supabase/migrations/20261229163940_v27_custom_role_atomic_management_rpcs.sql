-- DeskFlow V2.7: atomic custom-role save/deactivation RPCs.
-- This migration has already been applied to the connected Supabase project.

create or replace function public.save_custom_role(
  p_role_id uuid,
  p_name text,
  p_description text,
  p_permissions text[]
) returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_user uuid := auth.uid();
  v_org uuid;
  v_role_id uuid;
  v_name text := trim(coalesce(p_name,''));
  v_slug text;
  v_permission_count integer;
begin
  if v_user is null then raise exception 'Authentication required' using errcode='28000'; end if;
  if not private.has_permission('team.manage_roles') then
    raise exception 'Missing team.manage_roles permission' using errcode='42501';
  end if;
  if v_name = '' or length(v_name)>60 then raise exception 'Role name must be 1–60 characters' using errcode='22023'; end if;
  select organization_id into v_org from public.profiles where id=v_user;
  if v_org is null then raise exception 'Workspace profile not found'; end if;

  select count(*) into v_permission_count
  from unnest(coalesce(p_permissions,'{}'::text[])) requested(key)
  left join public.permission_catalog c on c.key=requested.key
  where c.key is null or c.key='org.settings.manage';
  if v_permission_count>0 then
    raise exception 'Unknown or reserved permission in role definition' using errcode='22023';
  end if;

  if p_role_id is null then
    v_slug := 'custom_' || replace(gen_random_uuid()::text,'-','');
    insert into public.organization_roles(organization_id,name,slug,description,is_system,is_active)
    values(v_org,v_name,v_slug,nullif(trim(coalesce(p_description,'')),''),false,true)
    returning id into v_role_id;
  else
    update public.organization_roles
    set name=v_name, description=nullif(trim(coalesce(p_description,'')),'')
    where id=p_role_id and organization_id=v_org and is_system=false
    returning id into v_role_id;
    if v_role_id is null then raise exception 'Custom role not found or cannot be edited' using errcode='P0002'; end if;
    delete from public.role_permissions where role_id=v_role_id;
  end if;

  insert into public.role_permissions(role_id,permission_key)
  select v_role_id, distinct_permission
  from (select distinct unnest(coalesce(p_permissions,'{}'::text[])) as distinct_permission) p;

  insert into public.activity_log(organization_id,actor_id,action,target_type,target_id,metadata)
  values(v_org,v_user,case when p_role_id is null then 'created_role' else 'updated_role' end,'role',v_role_id,jsonb_build_object('name',v_name));

  return v_role_id;
end;
$$;

create or replace function public.deactivate_custom_role(p_role_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_user uuid := auth.uid();
  v_org uuid;
  v_role_name text;
begin
  if v_user is null then raise exception 'Authentication required' using errcode='28000'; end if;
  if not private.has_permission('team.manage_roles') then
    raise exception 'Missing team.manage_roles permission' using errcode='42501';
  end if;
  select organization_id into v_org from public.profiles where id=v_user;
  select name into v_role_name from public.organization_roles
  where id=p_role_id and organization_id=v_org and is_system=false and is_active=true;
  if v_role_name is null then raise exception 'Custom role not found or already inactive' using errcode='P0002'; end if;
  if exists(select 1 from public.profiles where role_id=p_role_id) then
    raise exception 'Reassign all members before deactivating this role' using errcode='23503';
  end if;
  update public.organization_roles set is_active=false where id=p_role_id and organization_id=v_org and is_system=false;
  insert into public.activity_log(organization_id,actor_id,action,target_type,target_id,metadata)
  values(v_org,v_user,'deactivated_role','role',p_role_id,jsonb_build_object('name',v_role_name));
end;
$$;

revoke all on function public.save_custom_role(uuid,text,text,text[]) from public,anon;
revoke all on function public.deactivate_custom_role(uuid) from public,anon;
grant execute on function public.save_custom_role(uuid,text,text,text[]) to authenticated;
grant execute on function public.deactivate_custom_role(uuid) to authenticated;
