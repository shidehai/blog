# Maintenance and security

## Release boundary

The restricted SSH deploy key updates only the site. CMS, SQL migrations, Compose, PostgreSQL versions, host units and recovery tooling ship through reviewed maintenance releases. Record current/previous site and CMS digests, installed migration checksums and a verified backup before maintenance. Additive schema expansion precedes removal; old retained images must remain compatible. Never blindly apply an old schema snapshot after restoring a full database.

## HTTP and availability

| Surface | Policy |
| --- | --- |
| Public documents and RSC | private, no-store; current published CMS projection |
| /media/UUID | no-store, only currently public references |
| /api/content-generation | no-store; version number only |
| /sitemap.xml, /robots.txt | configured SITE_URL; current published URLs only |
| /_next/static/* | fingerprinted code assets, immutable |
| /admin pages, owner APIs and private images | owner session required, private/no-store; login and code assets are public/noindex |
| Internal /admin/api/public/* | separate server reader token, published projection only |
| /healthz, /admin/healthz | process liveness; check a content route to verify database-backed reads |

Both applications send their production security headers, including HSTS, framing denial, nosniff and same-origin script/connect policies. Next hydration needs the current inline script allowance. The CMS caps multipart uploads at 21,000,000 bytes while reading the request, with a 20 MiB limit on the image itself. CMS and site media routes verify current access instead of exposing a static upload directory. The site checks CMS availability before reading content and returns 503 on failure; healthz alone does not prove public content is available. Existing pages check generation on navigation/focus/return and reload the document when it changes, including a previously cached 404.

## Accounts and secrets

There is one owner, no registration or roles UI. Passwords use async scrypt and independent salts; cookies are HttpOnly/SameSite Strict and Secure under HTTPS. Database stores session token hashes. Origin checks protect writes; login attempts are persistently rate limited. Owner reset is a local management command and revokes old sessions. CMS_TRUST_PROXY defaults false; do not enable trust in arbitrary forwarded addresses to evade login limits.

Use a dedicated schema-owning database role with no legacy-table grants. Site has no database connection and its reader token cannot call admin APIs. Keep owner password, DB credentials, CMS_READ_TOKEN, Restic credentials, GHCR pull credential, forced SSH key and alert secrets in a password manager/protected host environment. Rotate the reader token in both CMS and site runtime together; rotating credentials does not require embedding them in a rebuilt image.

A full encrypted database backup contains authentication state. Content bundles omit owner and sessions but include private drafts and raw source history; store them privately. A restored authentication database may need owner reset after suspected exposure. A content-only restore always uses the target owner's access setup.

## Host and dependencies

Production site and CMS ports bind only to host loopback. Keep the PostgreSQL data network internal, restrict administration SSH, disable unrestricted duplicate deploy keys and use pinned host keys. CMS/media and backup staging permissions must match container UID/GID. Monitor storage and offsite backup freshness; logs and alerts must omit bodies, credentials and private file paths.

Before deploying, run `pnpm audit --prod --audit-level high`. Scan the site, CMS, PostgreSQL and backup images with a pinned Trivy release and a current vulnerability database: `trivy image --scanners vuln --severity HIGH,CRITICAL --exit-code 1 <image>`. Include unfixed findings and do not suppress vulnerabilities. Maintain bounded Docker log retention and planned host patch/reboot windows. Package/license evidence for the new editor and renderer is in author-cms/DEPENDENCIES.md. The former CMS runtime and SDK are removed; the retained offline snapshot converter has no dependency on that platform.

If download/scan infrastructure fails, record that as unverified instead of
calling the image gate passed. Native image optimization is disabled in both
apps because they use original img delivery. Fontsource assets keep font builds
independent of Google Fonts; actual Sharp/libvips and CJK rendering stay covered
by the CMS image smoke.

Application runtime images use the patched Node 24.23.0/Alpine 3.23 base. Only
build/development stages keep npm, Corepack and Yarn; runtime applications and
management CLIs run node directly. The image smoke asserts the Node patch and
absence of those global toolchains. Scan the actual final image IDs, since a
clean application audit does not cover OS packages or the base image's npm tree.

Compose builds the database and backup targets from `deploy/infra.Dockerfile`.
Restic is compiled in a digest-pinned Go builder. PostgreSQL 17 keeps its upstream
entrypoint and data layout; Alpine `su-exec` drops to the `postgres` user in place
of the old Go `gosu` binary. The backup target uses the same PostgreSQL client
version as the server. Rebuild these targets when rotating their pins.
