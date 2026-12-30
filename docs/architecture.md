# Installation and Architecture Guide

This guide deploys one MikroTik router to one Supabase project. It is written for RouterOS 7.13 or newer. Follow the steps in order and do not put real credentials into the GitHub repository.

## 1. Architecture

```text
MikroTik Router --HTTPS POST--> Supabase Edge Function --> PostgreSQL
       |                                  ^                  |
       |-- heartbeat --------------------|                  |-- pg_cron: offline detection
       |-- boot -------------------------|                  |
       |-- config_poll ------------------|                  |
       |-- config_applied -------------->|                  |
```

All router connections are initiated outbound from the MikroTik device. This is compatible with CGNAT because the router does not need to accept an inbound connection.

## 2. Create and initialize the Supabase project

1. Create a new Supabase project.
2. Open **SQL Editor** in the Supabase Dashboard.
3. Run the complete migration file: `supabase/migrations/20261230_000001_initial_monitor.sql`.
4. The final query should return one router row with `device_name = mikrotik-main`.
5. If you want a different device name, change `mikrotik-main` consistently in the migration and `routeros/install.rsc` before running the migration or importing the script.

This package is designed for a clean project or a project that does not already contain conflicting objects with the same names. Review the migration before running it in an existing production project.

## 3. Generate a device token

On Windows, open PowerShell in the extracted project directory and run:

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\generate-token.ps1
```

The script prints a cryptographically random 64-character hexadecimal token.

Copy the token to a password manager or another secure location. Do not paste it into GitHub, chat, screenshots, or issue reports.

In Supabase, open **Edge Functions → Secrets** and create:

- **Name:** `MIKROTIK_DEVICE_TOKEN`
- **Value:** the generated 64-character token

The Secret name must match exactly.

## 4. Deploy the Supabase Edge Function

1. Open **Supabase Dashboard → Edge Functions**.
2. Create a function named exactly `mikrotik-monitor`.
3. Use the code in `supabase/functions/mikrotik-monitor/index.ts`.
4. In the function settings, disable the platform-level **Verify JWT** option. The function performs its own device-token validation using the `x-device-token` request header. Do not remove this validation from the code.
5. Deploy the function.
6. Open **Project Settings → API** and copy the Project URL and Publishable key.

The function uses server-side Supabase credentials from its environment. Never copy the `service_role` key or a Supabase Secret key into the router script or browser code.

## 5. Configure the RouterOS installer

Open `routeros/install.rsc` in a plain-text editor. Replace all of the following placeholders in a **local copy**:

| Placeholder | Value |
|---|---|
| `PROJECT_REF` | The project reference only: the part between `https://` and `.supabase.co` |
| `sb_publishable_REPLACE_WITH_KEY` | The project's Publishable key |
| `REPLACE_WITH_64_CHAR_HEX_TOKEN` | The same token stored in the `MIKROTIK_DEVICE_TOKEN` Secret |
| `mikrotik-main` | The exact `device_name` in `public.routers` |

Example: for `https://abc123.supabase.co`, the project reference is `abc123`.

Before importing, search the local file for `REPLACE` and `PROJECT_REF` to ensure that no placeholder remains. Never commit the configured file containing the real token.

## 6. Back up and import the RouterOS script

1. Create a RouterOS backup and export before making changes.
2. Upload the configured local copy of `install.rsc` to **Winbox → Files**.
3. If the installed RouterOS version supports `dry-run`, validate the file first:

```routeros
/import file-name=install.rsc verbose=yes dry-run=yes
```

4. If the dry run reports no errors, perform the actual import:

```routeros
/import file-name=install.rsc verbose=yes
```

The installer creates or replaces only this package's scripts and schedulers with the `sbmon-` prefix. It does not modify WAN, NAT, firewall, DHCP, bridge, Wi-Fi, or unrelated RouterOS settings.

## 7. Test the connection

Run these commands in the MikroTik Terminal:

```routeros
/system script run sbmon-test
/system script run sbmon-config-poll
/system script run sbmon-heartbeat
```

Then inspect the logs and schedulers:

```routeros
/log print where message~"SBMON"
/system scheduler print detail where name~"sbmon-"
```

In the Supabase SQL Editor, run the contents of `sql/verify.sql`. The router's `is_online` value should become `true`, and `last_seen_at` should show a recent timestamp.

## 8. Change the heartbeat interval

The `public.routers.heartbeat_interval_seconds` field accepts 60, 120, 300, 600, 900, or 1800 seconds. The router polls for configuration once per minute, updates its local heartbeat scheduler, and reports the applied value in `applied_heartbeat_interval_seconds`.

Supabase marks the router offline after three times the last acknowledged interval. The `pg_cron` job checks once per minute. The `offline` event timestamp is the detection time, not necessarily the exact physical disconnection time.

## 9. Uninstall

If you need to remove the RouterOS portion, upload and import `routeros/uninstall.rsc`. It removes only scripts and schedulers whose names begin with `sbmon-`. It does not remove any Supabase tables, rows, functions, or events.

## Compatibility and scope

- Target: RouterOS 7.13 or newer.
- RouterOS 6 is not supported by this package.
- One router per Supabase project.
- Heartbeat monitoring only. One-Time Check is not implemented in this release.
