-- Initial schema for MikroTik -> Supabase Monitor.
-- One Supabase project is paired with one MikroTik router in this release.
-- Heartbeat-only mode; website-controlled one-time checks are not included.

-- MikroTik Monitor - clean Supabase bootstrap
-- Target: a NEW / otherwise empty Supabase project.
-- One Supabase project is paired with ONE MikroTik router in this package.
-- RouterOS sends outbound HTTPS only; no inbound ports or port forwarding are needed.

-- Supabase-hosted projects support pg_cron. pg_cron is used to mark stale routers offline.
create extension if not exists pg_cron;

create table if not exists public.routers (
    id uuid primary key default gen_random_uuid(),
    device_name text not null unique,
    model text not null default 'MikroTik RouterOS 7',
    is_online boolean not null default false,
    monitoring_mode text not null default 'heartbeat'
        check (monitoring_mode = 'heartbeat'),
    heartbeat_interval_seconds integer not null default 60
        check (heartbeat_interval_seconds in (60, 120, 300, 600, 900, 1800)),
    applied_heartbeat_interval_seconds integer
        check (
            applied_heartbeat_interval_seconds is null
            or applied_heartbeat_interval_seconds in (60, 120, 300, 600, 900, 1800)
        ),
    last_seen_at timestamptz,
    last_boot_at timestamptz,
    last_offline_at timestamptz,
    last_control_seen_at timestamptz,
    last_config_applied_at timestamptz,
    created_at timestamptz not null default now()
);

create table if not exists public.router_events (
    id uuid primary key default gen_random_uuid(),
    router_id uuid not null references public.routers(id) on delete cascade,
    event_type text not null
        check (event_type in ('online', 'boot', 'offline', 'reconnected')),
    occurred_at timestamptz not null default now(),
    details jsonb not null default '{}'::jsonb
);

create index if not exists idx_router_events_router_time
    on public.router_events (router_id, occurred_at desc);

create index if not exists idx_routers_last_seen
    on public.routers (last_seen_at);

-- Dashboard administrator allowlist. Create the Auth user in Supabase first,
-- then insert that user's Auth UID into this table (see 02-register-admin.sql).
create table if not exists public.admin_users (
    user_id uuid primary key references auth.users(id) on delete cascade,
    created_at timestamptz not null default now()
);

alter table public.routers enable row level security;
alter table public.router_events enable row level security;
alter table public.admin_users enable row level security;

revoke all on table public.routers from public, anon, authenticated;
revoke all on table public.router_events from public, anon, authenticated;
revoke all on table public.admin_users from public, anon, authenticated;

grant select on table public.routers, public.router_events to authenticated;
grant update (heartbeat_interval_seconds) on table public.routers to authenticated;

create or replace function public.is_monitor_admin()
returns boolean
language sql
stable
security definer
set search_path = ''
as $function$
    select exists (
        select 1
        from public.admin_users
        where user_id = (select auth.uid())
    );
$function$;

revoke all on function public.is_monitor_admin() from public, anon, authenticated;
grant execute on function public.is_monitor_admin() to authenticated;

drop policy if exists monitor_admin_read_routers on public.routers;
create policy monitor_admin_read_routers
on public.routers
for select
to authenticated
using ((select public.is_monitor_admin()));

drop policy if exists monitor_admin_update_heartbeat_interval on public.routers;
create policy monitor_admin_update_heartbeat_interval
on public.routers
for update
to authenticated
using ((select public.is_monitor_admin()))
with check ((select public.is_monitor_admin()));

drop policy if exists monitor_admin_read_router_events on public.router_events;
create policy monitor_admin_read_router_events
on public.router_events
for select
to authenticated
using ((select public.is_monitor_admin()));

-- Atomic presence update: update current status and append transition event
-- in the same PostgreSQL transaction, preventing missed/doubled transitions.
create or replace function public.record_router_presence(
    p_device_name text,
    p_event_type text
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $function$
declare
    v_router public.routers%rowtype;
    v_now timestamptz;
    v_recorded_event text := null;
begin
    if p_event_type is null or p_event_type not in ('boot', 'heartbeat') then
        raise exception 'Unsupported presence event';
    end if;

    select *
      into v_router
      from public.routers
     where device_name = p_device_name
     for update;

    if not found then
        raise exception 'Router not registered';
    end if;

    v_now := clock_timestamp();

    if p_event_type = 'boot' then
        v_recorded_event := 'boot';
        update public.routers
           set is_online = true,
               last_seen_at = v_now,
               last_boot_at = v_now
         where id = v_router.id;
    else
        if not v_router.is_online then
            if v_router.last_seen_at is null then
                v_recorded_event := 'online';
            else
                v_recorded_event := 'reconnected';
            end if;
        end if;

        update public.routers
           set is_online = true,
               last_seen_at = v_now
         where id = v_router.id;
    end if;

    if v_recorded_event is not null then
        insert into public.router_events (
            router_id,
            event_type,
            occurred_at,
            details
        ) values (
            v_router.id,
            v_recorded_event,
            v_now,
            jsonb_build_object(
                'source', 'mikrotik',
                'reported_event', p_event_type,
                'previous_last_seen_at', v_router.last_seen_at
            )
        );
    end if;

    return jsonb_build_object(
        'ok', true,
        'device_name', p_device_name,
        'event_type', p_event_type,
        'recorded_event', v_recorded_event,
        'received_at', v_now
    );
end;
$function$;

revoke all on function public.record_router_presence(text, text) from public, anon, authenticated;
grant execute on function public.record_router_presence(text, text) to service_role;

-- Detect a missed heartbeat. The threshold is 3x the last interval acknowledged
-- by the router (fallback: desired interval, then 60 seconds).
create or replace function public.mark_stale_routers_offline()
returns integer
language plpgsql
security definer
set search_path = ''
as $function$
declare
    v_count integer;
begin
    with stale as (
        update public.routers as r
           set is_online = false,
               last_offline_at = clock_timestamp()
         where r.is_online = true
           and r.monitoring_mode = 'heartbeat'
           and r.last_seen_at is not null
           and r.last_seen_at < clock_timestamp() - make_interval(
               secs => coalesce(
                   r.applied_heartbeat_interval_seconds,
                   r.heartbeat_interval_seconds,
                   60
               ) * 3
           )
        returning r.id, r.last_seen_at,
                  coalesce(r.applied_heartbeat_interval_seconds,
                           r.heartbeat_interval_seconds, 60) as interval_seconds
    ), inserted as (
        insert into public.router_events (
            router_id, event_type, occurred_at, details
        )
        select
            id,
            'offline',
            clock_timestamp(),
            jsonb_build_object(
                'reason', 'heartbeat_timeout',
                'last_seen_at', last_seen_at,
                'heartbeat_interval_seconds', interval_seconds,
                'timeout_seconds', interval_seconds * 3
            )
        from stale
        returning id
    )
    select count(*) into v_count from inserted;

    return v_count;
end;
$function$;

revoke all on function public.mark_stale_routers_offline() from public, anon, authenticated;
grant execute on function public.mark_stale_routers_offline() to postgres;

-- Create the default device record. Change this value here if desired,
-- and use the exact same device name in the RouterOS .rsc file.
insert into public.routers (device_name, model)
values ('mikrotik-main', 'MikroTik RouterOS 7')
on conflict (device_name) do nothing;

-- Keep exactly one offline-check job with this name. It runs once per minute.
do $block$
declare
    v_job_id bigint;
begin
    for v_job_id in
        select jobid from cron.job where jobname = 'sbmon-offline-check'
    loop
        perform cron.unschedule(v_job_id);
    end loop;

    perform cron.schedule(
        'sbmon-offline-check',
        '* * * * *',
        'select public.mark_stale_routers_offline();'
    );
end;
$block$;

-- Show the router row and UUID after setup.
select id, device_name, model, monitoring_mode, heartbeat_interval_seconds
from public.routers
where device_name = 'mikrotik-main';
