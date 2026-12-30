# Removes only scripts/schedulers installed by this portable package.
# It does not modify any other MikroTik configuration or Supabase data.
/system scheduler remove [find where name="sbmon-heartbeat"]
/system scheduler remove [find where name="sbmon-boot-startup"]
/system scheduler remove [find where name="sbmon-config-startup"]
/system scheduler remove [find where name="sbmon-config-every-minute"]
/system script remove [find where name="sbmon-heartbeat"]
/system script remove [find where name="sbmon-boot"]
/system script remove [find where name="sbmon-config-poll"]
/system script remove [find where name="sbmon-test"]
:log info "SBMON: portable MikroTik Monitor scripts and schedulers removed"
