# MikroTik to Supabase Monitor

Reusable single-router monitoring package for RouterOS 7.13+ and Supabase. It sends boot and heartbeat events over outbound HTTPS, records offline/reconnect transitions, and supports changing the heartbeat interval from the Supabase database.

**This release implements Heartbeat mode only. One-Time Check is not implemented.**

Start with the Persian setup guide in [`docs/architecture-fa.md`](docs/architecture-fa.md). For publishing this project on GitHub without using Git commands, see [`docs/github-upload-fa.md`](docs/github-upload-fa.md).

Security: never commit device tokens, Supabase secret/service-role keys, database passwords, backups, or real router exports. This package is designed for one router per Supabase project. Uploading it to GitHub does not deploy it to Supabase. No license is included yet.
