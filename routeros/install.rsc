# MikroTik Monitor - portable RouterOS 7 installer (corrected)
# Target: RouterOS 7.13 or newer.
# Requires RouterOS :deserialize and :onerror support.
#
# SAFETY:
# - This installer only manages entries named sbmon-*.
# - It does NOT change WAN, firewall, NAT, DHCP, bridge, Wi-Fi, or VPN settings.
# - Re-import removes/recreates only this package's exact script/scheduler names.
# - Do not upload a configured copy containing real credentials to a public repo.
#
# BEFORE IMPORT: use Replace All in a text editor:
#   PROJECT_REF                         -> Supabase project ref (no scheme/domain)
#   sb_publishable_REPLACE_WITH_KEY    -> Supabase Publishable key
#   REPLACE_WITH_64_CHAR_HEX_TOKEN     -> same value as Supabase Secret
#   mikrotik-main                      -> exact device_name registered in Supabase
#
# Supported Heartbeat intervals:
#   60, 120, 300, 600, 900, 1800 seconds
#   (1, 2, 5, 10, 15, 30 minutes)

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
        :local response [/tool fetch url=$endpoint http-method=post check-certificate=yes http-header-field=$headers http-data=$payload as-value output=user]
        :if (($response->"status") != "finished") do={
            :error "Heartbeat request did not finish"
        }
        :local reply [:deserialize from=json value=($response->"data")]
        :if (($reply->"ok") != true) do={
            :error "Supabase did not confirm the heartbeat"
        }
        :log info "SBMON: heartbeat confirmed by Supabase"
    } do={
        :log warning ("SBMON: heartbeat failed: " . $fetchError)
    }
}

# Boot event sender. Retries if Internet/DNS/TLS is not ready after startup.
/system script add name="sbmon-boot" policy=ftp,read,write,test source={
    :local endpoint "https://PROJECT_REF.supabase.co/functions/v1/mikrotik-monitor"
    :local headers "Content-Type:application/json,apikey:sb_publishable_REPLACE_WITH_KEY,x-device-token:REPLACE_WITH_64_CHAR_HEX_TOKEN"
    :local payload "{\"event_type\":\"boot\",\"device_name\":\"mikrotik-main\"}"
    :local sent false

    :for attempt from=1 to=6 do={
        :if ($sent = false) do={
            :onerror fetchError in={
                :local response [/tool fetch url=$endpoint http-method=post check-certificate=yes http-header-field=$headers http-data=$payload as-value output=user]
                :if (($response->"status") != "finished") do={
                    :error "Boot request did not finish"
                }
                :local reply [:deserialize from=json value=($response->"data")]
                :if (($reply->"ok") != true) do={
                    :error "Supabase did not confirm the boot event"
                }
                :set sent true
                :log info "SBMON: boot event confirmed by Supabase"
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

# Read heartbeat configuration from Supabase, update the local scheduler,
# and acknowledge the applied interval back to Supabase.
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
        :if (($config->"ok") != true) do={
            :error "Supabase returned an unsuccessful config response"
        }

        # Convert API values safely. applied_* can be JSON null on first run.
        :local rawDesired ($config->"heartbeat_interval_seconds")
        :local desiredSeconds [:tonum $rawDesired]
        :if ([:typeof $desiredSeconds] = "nil") do={
            :error "Missing or invalid heartbeat_interval_seconds in API response"
        }

        :local rawApplied ($config->"applied_heartbeat_interval_seconds")
        :local appliedSeconds -1
        :if ([:typeof $rawApplied] != "nil") do={
            :local parsedApplied [:tonum $rawApplied]
            :if ([:typeof $parsedApplied] != "nil") do={
                :set appliedSeconds $parsedApplied
            }
        }

        # Map only the explicitly supported intervals.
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

        # RouterOS scheduler interval is a time value. Convert the API string
        # to a time value before comparing; avoid string-vs-time comparisons.
        :local desiredTime [:totime $desiredInterval]
        :if ([:typeof $desiredTime] = "nil") do={
            :error ("Could not convert interval to RouterOS time: " . $desiredInterval)
        }

        :local schedulerIds [/system scheduler find where name=$schedulerName]
        :if ([:len $schedulerIds] = 0) do={
            :error "SBMON heartbeat scheduler not found"
        }
        :if ([:len $schedulerIds] > 1) do={
            :error "More than one SBMON heartbeat scheduler was found"
        }

        :local schedulerId [:pick $schedulerIds 0]
        :local currentInterval [/system scheduler get $schedulerId interval]
        :local intervalChanged false

        :if ($currentInterval != $desiredTime) do={
            /system scheduler set $schedulerId interval=$desiredTime
            :set intervalChanged true
            :log info ("SBMON: heartbeat interval changed to " . $desiredInterval)
        }

        # Acknowledge if the local scheduler changed or Supabase has not yet
        # recorded this interval as applied (including the initial NULL value).
        :if (($intervalChanged = true) || ($appliedSeconds != $desiredSeconds)) do={
            :local ackPayload ("{\"event_type\":\"config_applied\",\"device_name\":\"mikrotik-main\",\"heartbeat_interval_seconds\":" . $desiredSeconds . "}")
            :local ackResponse [/tool fetch url=$endpoint http-method=post check-certificate=yes http-header-field=$headers http-data=$ackPayload as-value output=user]
            :if (($ackResponse->"status") != "finished") do={
                :error "Supabase config acknowledgement did not finish"
            }
            :local ackReply [:deserialize from=json value=($ackResponse->"data")]
            :if (($ackReply->"ok") != true) do={
                :error "Supabase did not confirm the applied interval"
            }
            :log info ("SBMON: interval acknowledged: " . $desiredInterval)
        }

        :log info "SBMON: configuration poll completed"
    } do={
        :log warning ("SBMON: configuration poll failed: " . $fetchError)
    }
}

# Safe connectivity test. It authenticates and checks the database but changes
# no router status or event history.
/system script add name="sbmon-test" policy=ftp,read,test source={
    :local endpoint "https://PROJECT_REF.supabase.co/functions/v1/mikrotik-monitor"
    :local headers "Content-Type:application/json,apikey:sb_publishable_REPLACE_WITH_KEY,x-device-token:REPLACE_WITH_64_CHAR_HEX_TOKEN"
    :local payload "{\"event_type\":\"test\",\"device_name\":\"mikrotik-main\"}"

    :onerror fetchError in={
        :local response [/tool fetch url=$endpoint http-method=post check-certificate=yes http-header-field=$headers http-data=$payload as-value output=user]
        :if (($response->"status") != "finished") do={
            :error "Test request did not finish"
        }
        :local reply [:deserialize from=json value=($response->"data")]
        :if (($reply->"ok") != true) do={
            :error "Supabase test was not successful"
        }
        :put ($response->"data")
        :log info "SBMON: Supabase connectivity test passed"
    } do={
        :log warning ("SBMON: test failed: " . $fetchError)
    }
}

# Schedulers. The heartbeat starts after startup at the configured interval.
# The startup config poll applies the interval stored in Supabase immediately.
/system scheduler add name="sbmon-heartbeat" start-time=startup interval=1m on-event="sbmon-heartbeat" policy=ftp,read,write,test
/system scheduler add name="sbmon-boot-startup" start-time=startup interval=0s on-event="sbmon-boot" policy=ftp,read,write,test
/system scheduler add name="sbmon-config-startup" start-time=startup interval=0s on-event="sbmon-config-poll" policy=ftp,read,write,test
/system scheduler add name="sbmon-config-every-minute" start-time=startup interval=1m on-event="sbmon-config-poll" policy=ftp,read,write,test

:log info "SBMON: portable MikroTik Monitor installed. Check logs for first connection."
