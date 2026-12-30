# Contributing

Before proposing a change:

1. Never include a real Supabase key, device token, database password, router export, or backup.
2. Keep the package single-router unless a complete multi-device authentication design is added.
3. Test SQL on a disposable Supabase project before recommending production use.
4. Test RouterOS scripts on a non-production device or a safe test router first.
5. Document supported RouterOS versions and any new required permissions.
6. Update `README.md`, `docs/architecture-fa.md`, and `CHANGELOG.md` when behavior changes.

Please include RouterOS version, model, Supabase function response status, and sanitized logs when reporting a bug. Redact all secrets and public IPs if they are not needed for diagnosis.
