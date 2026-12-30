# MikroTik Monitor - portable RouterOS 7 installer
# Target: RouterOS 7.13 or newer (built-in :deserialize and :onerror are required).
# This file ONLY creates the SBMON scripts and schedulers. It does not alter WAN,
# firewall, DHCP, NAT, bridge, Wi-Fi, or existing non-SBMON settings.
#
# BEFORE IMPORT: in a text editor, use Replace All for these placeholders:
#   PROJECT_REF                         -> Supabase project ref (URL only, no https://)
#   sb_publishable_REPLACE_WITH_KEY    -> Supabase Publishable key
#   REPLACE_WITH_64_CHAR_HEX_TOKEN     -> same token stored as Supabase Secret
#   mikrotik-main                      -> exact device_name inserted by 00-bootstrap.sql
#
# Import is repeatable: it removes/recreates ONLY entries named sbmon-*.

# Remove only this package's previous scheduler entries.
/system scheduler remove [find where name="sbmon-heartbeat"]
/system scheduler remove [find where name="sbmon-boot-startup"]
/system scheduler remove [find where name="sbmon-config-startup"]
/system scheduler remove [find where name="sbmon-config-every-minute"]

# Remove only this package's previous scripts.
/system script remove [find where name="sbmon-heartbeat"]
/system script remove [find where name="sbmon-boot"]
/system script remove [find where name="sbmon-config-poll"]
/system script remove [find where name="sbmon-test"]

# Heartbeat sender.
/system script add name="sbmon-heartbeat" policy=ftp,read,write,test source={
    :local endpoint "https://PROJECT_REF.supabase.co/functions/v1/mikrotik-monitor"
    :local headers "Content-Type:application/json,apikey:sb_publishable_REPLACE_WITH_KEY,x-device-token:REPLACE_WITH_64_CHAR_HEX_TOKEN"
    :local payload "{\"event_type\":\"heartbeat\",\"device_name\":\"mikrotik-main\"}"

    :onerror fetchError in={
        /tool fetch url=$endpoint http-method=post check-certificate=yes http-header-field=$headers http-data=$payload output=none
        :log info "SBMON: heartbeat delivered"
    } do={
        :log warning ("SBMON: heartbeat failed: " . $fetchError)
    }
}

# Boot event sender. Retries while Internet/DNS/TLS is not ready after startup.
/system script add name="sbmon-boot" policy=ftp,read,write,test source={
    :local endpoint "https://PROJECT_REF.supabase.co/functions/v1/mikrotik-monitor"
    :local headers "Content-Type:application/json,apikey:sb_publishable_REPLACE_WITH_KEY,x-device-token:REPLACE_WITH_64_CHAR_HEX_TOKEN"
    :local payload "{\"event_type\":\"boot\",\"device_name\":\"mikrotik-main\"}"
    :local sent false

    :for attempt from=1 to=6 do={
        :if ($sent = false) do={
            :onerror fetchError in={
                /tool fetch url=$endpoint http-method=post check-certificate=yes http-header-field=$headers http-data=$payload output=none
                :set sent true
                :log info "SBMON: boot event delivered"
            } do={
                :log warning ("SBMON: boot attempt " . $attempt . " failed: " . $fetchError)
                :delay 10s
            }
        }
    }

    :if ($sent = false) do={
        :log error "SBMON: boot event could not be delivered after 6 attempts"
    }
}

# Reads heartbeat interval from Supabase, updates the local scheduler,
# then acknowledges the applied interval back to Supabase.
/system script add name="sbmon-config-poll" policy=ftp,read,write,test source={
    :local endpoint "https://PROJECT_REF.supabase.co/functions/v1/mikrotik-monitor"
    :local headers "Content-Type:application/json,apikey:sb_publishable_REPLACE_WITH_KEY,x-device-token:REPLACE_WITH_64_CHAR_HEX_TOKEN"
    :local payload "{\"event_type\":\"config_poll\",\"device_name\":\"mikrotik-main\"}"
    :local schedulerName "sbmon-heartbeat"

    :onerror fetchError in={
        :local response [/tool fetch url=$endpoint http-method=post check-certificate=yes http-header-field=$headers http-data=$payload as-value output=user]
        :if (($response->"status") != "finished") do={
            :error "Supabase config poll did not finish"
        }

        :local config [:deserialize from=json value=($response->"data")]
        :local desiredSeconds [:tonum ($config->"heartbeat_interval_seconds")]
        :local appliedSeconds [:tonum ($config->"applied_heartbeat_interval_seconds")]

        :local desiredInterval ""
        :if ($desiredSeconds = 60) do={ :set desiredInterval "1m" }
        :if ($desiredSeconds = 120) do={ :set desiredInterval "2m" }
        :if ($desiredSeconds = 300) do={ :set desiredInterval "5m" }
        :if ($desiredSeconds = 600) do={ :set desiredInterval "10m" }
        :if ($desiredSeconds = 900) do={ :set desiredInterval "15m" }
        :if ($desiredSeconds = 1800) do={ :set desiredInterval "30m" }

        :if ([:len $desiredInterval] = 0) do={
            :error ("Unsupported heartbeat interval: " . $desiredSeconds)
        }

        :local schedulerIds [/system scheduler find where name=$schedulerName]
        :if ([:len $schedulerIds] = 0) do={
            :error "SBMON heartbeat scheduler not found"
        }
        :local schedulerId [:pick $schedulerIds 0]
        :local currentInterval [/system scheduler get $schedulerId interval]
        :local intervalChanged false

        :if ($currentInterval != $desiredInterval) do={
            /system scheduler set $schedulerId interval=$desiredInterval
            :set intervalChanged true
            :log info ("SBMON: heartbeat interval changed to " . $desiredInterval)
        }

        :if (($intervalChanged = true) || ($appliedSeconds != $desiredSeconds)) do={
            :local ackPayload ("{\"event_type\":\"config_applied\",\"device_name\":\"mikrotik-main\",\"heartbeat_interval_seconds\":" . $desiredSeconds . "}")
            /tool fetch url=$endpoint http-method=post check-certificate=yes http-header-field=$headers http-data=$ackPayload output=none
            :log info ("SBMON: interval acknowledged: " . $desiredInterval)
        }

        :log info "SBMON: configuration poll completed"
    } do={
        :log warning ("SBMON: configuration poll failed: " . $fetchError)
    }
}


# Safe connectivity test. It authenticates and checks the database but changes no status/history.
/system script add name="sbmon-test" policy=ftp,read,write,test source={
    :local endpoint "https://PROJECT_REF.supabase.co/functions/v1/mikrotik-monitor"
    :local headers "Content-Type:application/json,apikey:sb_publishable_REPLACE_WITH_KEY,x-device-token:REPLACE_WITH_64_CHAR_HEX_TOKEN"
    :local payload "{\"event_type\":\"test\",\"device_name\":\"mikrotik-main\"}"

    :onerror fetchError in={
        /tool fetch url=$endpoint http-method=post check-certificate=yes http-header-field=$headers http-data=$payload output=user
        :log info "SBMON: Supabase connectivity test completed"
    } do={
        :log warning ("SBMON: test failed: " . $fetchError)
    }
}

# Schedulers. Heartbeat starts at one minute; the first config poll applies
# the interval already stored in the Supabase row (default: 60 seconds).
/system scheduler add name="sbmon-heartbeat" interval=1m on-event="sbmon-heartbeat" policy=ftp,read,write,test
/system scheduler add name="sbmon-boot-startup" start-time=startup interval=0s on-event="sbmon-boot" policy=ftp,read,write,test
/system scheduler add name="sbmon-config-startup" start-time=startup interval=0s on-event="sbmon-config-poll" policy=ftp,read,write,test
/system scheduler add name="sbmon-config-every-minute" interval=1m on-event="sbmon-config-poll" policy=ftp,read,write,test

:log info "SBMON: portable MikroTik Monitor installed. Check logs for first connection."
