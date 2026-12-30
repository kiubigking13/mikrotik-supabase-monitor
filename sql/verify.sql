-- Current router status
select
    id,
    device_name,
    model,
    is_online,
    monitoring_mode,
    heartbeat_interval_seconds,
    applied_heartbeat_interval_seconds,
    last_seen_at,
    last_boot_at,
    last_offline_at,
    last_control_seen_at,
    last_config_applied_at
from public.routers
where device_name = 'mikrotik-main';

-- Recent status events
select
    e.event_type,
    e.occurred_at,
    e.details
from public.router_events e
join public.routers r on r.id = e.router_id
where r.device_name = 'mikrotik-main'
order by e.occurred_at desc
limit 50;

-- Cron job status
select jobid, jobname, schedule, active
from cron.job
where jobname = 'sbmon-offline-check';

-- Recent Cron runs
select jobid, status, start_time, end_time, return_message
from cron.job_run_details
where jobid in (
    select jobid from cron.job where jobname = 'sbmon-offline-check'
)
order by start_time desc
limit 10;
