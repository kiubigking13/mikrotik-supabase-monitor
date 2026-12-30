# MikroTik to Supabase Monitor

A reusable, single-router monitoring package for MikroTik RouterOS 7.13+ and Supabase. The router sends outbound HTTPS requests to Supabase, so the setup works behind CGNAT without inbound port forwarding or a public IPv4 address.

> **Release:** 1.0.0  ·  **Monitoring mode:** Heartbeat only  ·  **Target RouterOS:** 7.13 or newer

[Installation and architecture](docs/architecture.md) · [Upload this project to GitHub](docs/github-upload.md) · [Security policy](SECURITY.md) · [Changelog](CHANGELOG.md) · [Contributing](CONTRIBUTING.md)

## Features

- Sends a `boot` event when the router starts.
- Sends periodic `heartbeat` events over HTTPS.
- Records `offline` when Supabase detects a missed heartbeat.
- Records `reconnected` when the router reports again after an offline transition.
- Allows the heartbeat interval to be changed in Supabase; the router polls for configuration and acknowledges the applied interval.
- Uses Supabase PostgreSQL, Row Level Security (RLS), an Edge Function, and `pg_cron` for offline detection.
- Uses outbound connections only, so CGNAT does not prevent telemetry delivery.

**Heartbeat mode is the only implemented mode in this release.** One-Time Check is not implemented and must not be presented as an available feature.

## Repository layout

```text
.
├── .github/
│   ├── ISSUE_TEMPLATE/
│   └── PULL_REQUEST_TEMPLATE.md
├── docs/
│   ├── architecture.md
│   └── github-upload.md
├── routeros/
│   ├── device-config.example.txt
│   ├── install.rsc
│   └── uninstall.rsc
├── scripts/
│   └── generate-token.ps1
├── sql/
│   ├── register-admin.sql
│   └── verify.sql
├── supabase/
│   ├── config.toml
│   ├── functions/mikrotik-monitor/index.ts
│   └── migrations/20261230_000001_initial_monitor.sql
├── CHANGELOG.md
├── CONTRIBUTING.md
├── README.md
└── SECURITY.md
```

## Requirements

- A new Supabase project, or an existing project without conflicting objects using the same table, function, or policy names.
- A MikroTik router running **RouterOS 7.13 or newer**.
- Outbound DNS and HTTPS connectivity from the router.
- A correct router clock and working HTTPS certificate validation.
- Administrator access to the Supabase project and MikroTik Winbox or Terminal during installation.

The RouterOS installer uses scripting features available in RouterOS 7.13+, including `:onerror` and `:deserialize`. See the [RouterOS 7.13 release notes](https://mikrotik.wiki/wiki/MikroTik_RouterOS_7.13.x) and the [official Scripting documentation](https://manual.mikrotik.com/docs/developer-guides/scripting/).

## Quick start

Follow the detailed [installation guide](docs/architecture.md). The high-level sequence is:

1. Create a Supabase project.
2. Run `supabase/migrations/20261230_000001_initial_monitor.sql` in the Supabase SQL Editor.
3. Generate a 64-character random hexadecimal device token using `scripts/generate-token.ps1`.
4. Add the token in Supabase Edge Function Secrets using the exact name `MIKROTIK_DEVICE_TOKEN`.
5. Deploy the Edge Function named `mikrotik-monitor` using `supabase/functions/mikrotik-monitor/index.ts`.
6. Disable the platform's **Verify JWT** option for this function. The function validates the `x-device-token` header itself. Do not remove that application-level token check.
7. Replace the documented placeholders in a local copy of `routeros/install.rsc`.
8. Back up the router configuration, review the script, and run a dry-run import first when supported by the installed RouterOS version.
9. Run the test and configuration-poll scripts, then verify the result using `sql/verify.sql`.

## RouterOS configuration placeholders

Before importing `routeros/install.rsc`, replace these placeholders in a **local copy**:

| Placeholder | Required value |
|---|---|
| `PROJECT_REF` | Supabase project reference from the project URL, without `https://` or `.supabase.co` |
| `sb_publishable_REPLACE_WITH_KEY` | The project's Publishable key |
| `REPLACE_WITH_64_CHAR_HEX_TOKEN` | The same device token stored in the `MIKROTIK_DEVICE_TOKEN` Supabase Secret |
| `mikrotik-main` | The exact `device_name` inserted in `public.routers` |

For example, if the project URL is `https://abc123.supabase.co`, set `PROJECT_REF` to `abc123`.

The PowerShell token generator creates a 64-character hexadecimal token. Never commit a real token or a configured RouterOS script to GitHub.

## Heartbeat interval and offline detection

- The default heartbeat interval is 60 seconds.
- Supported values are 60, 120, 300, 600, 900, and 1800 seconds.
- The router polls Supabase for configuration once per minute.
- When the desired interval changes, the router updates its local heartbeat scheduler and acknowledges the applied value to Supabase.
- Supabase marks the router offline after three times the last acknowledged interval. The `pg_cron` job checks for stale routers once per minute.
- The recorded `offline` timestamp is the time Supabase detects the missed heartbeat. It is not necessarily the exact physical time the connection was lost. The event details preserve the last successful heartbeat timestamp.

## Security

- **Never commit** `service_role`, `sb_secret_...`, database passwords, real device tokens, router backups, full router exports, certificates, or private keys.
- The Supabase Publishable key is intended for client-side use; the device token is a secret and must remain private.
- The device token is stored in the RouterOS script source. Restrict Winbox/SSH management access and script-reading permissions to trusted administrators.
- This release is designed for **one MikroTik router per Supabase project**. Do not extend it to multiple routers without designing and reviewing a proper per-device authentication model.
- `routeros/uninstall.rsc` removes only scripts and schedulers with the `sbmon-` prefix. It does not delete Supabase data.
- Read [SECURITY.md](SECURITY.md) before installing or publishing the project.

## GitHub is source hosting, not deployment

Uploading this repository to GitHub only stores the source code. It does not deploy the database migration or Edge Function to Supabase, configure the router, or host a monitoring dashboard. This release does not enable GitHub Actions or automatic deployment.

## License

No license is included yet. Unless a license is added, others do not automatically receive permission to use, modify, or redistribute this project. Keep the repository private until you have reviewed the source and decided how you want to license it.
