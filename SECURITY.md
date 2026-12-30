# Security Policy

## Supported scope

This repository is a single-router monitoring template for RouterOS 7.13+ and Supabase. It is not a general-purpose multi-tenant management service.

## Never commit secrets

Do not commit:

- `MIKROTIK_DEVICE_TOKEN` or any real device token;
- Supabase `sb_secret_...`, legacy `service_role` keys, or database passwords;
- `.env` files, router backups, full router exports, certificates, private keys, or customer data.

The RouterOS install file intentionally contains placeholders. Replace them only in a local copy. Keep the GitHub copy unchanged.

## Device token handling

The token is sent over HTTPS in the `x-device-token` header. It is also stored in the RouterOS script source, so users with enough router permissions may be able to read it. Restrict management access to trusted administrators and rotate the token in Supabase and on the router if it may have been exposed.

## Reporting a vulnerability

Do not publish working secrets or exploit details in a public issue. Contact the repository owner privately through GitHub's private contact method. This repository does not currently define a public security response SLA.
