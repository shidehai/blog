# Site and CMS deployment

Production runs Caddy, site, cms and PostgreSQL. Publishing content commits a CMS transaction. For a code release, build the site and CMS images from a reviewed commit. Neither build needs CMS or database credentials.

One hostname serves the public blog at `/` and the CMS at `/admin`. Set only SITE_DOMAIN; no CMS_DOMAIN or subdomain DNS record is required. Next.js builds the CMS with `/admin` as its fixed basePath. Caddy forwards `/admin` and `/admin/*` to CMS without stripping the prefix, and sends all other paths to site. Both applications must be upgraded together for this path change; no database/content migration is needed. CMS_ORIGIN and CMS_INTERNAL_URL remain root origins without `/admin`: clients add the shared prefix to HTTP paths. The host-only Secure cookie retains Path=/ and exact Origin checks.

For a first deployment on Debian 12, use the root `docker-compose.yml` and `sh scripts/setup-vps.sh`, following the [Chinese VPS guide](vps-first-deploy.md). The script creates protected configuration, builds the images sequentially, pins their actual local image IDs, initializes a new database and owner, and optionally restores a current CMS bundle with `--import DIR`. Repeating it preserves existing credentials, owner sessions and completed imports. The advanced host/registry setup below remains available; the forced SSH publisher still requires registry digest references.

## Host configuration

Use a dedicated checkout and protected configuration:

```sh
install -d -m 0755 /etc/blog
install -d -m 0700 /var/lib/blog/deploy
install -d -m 0755 /srv/blog/data
install -m 0600 ops/env/production.env.example /etc/blog/production.env
install -m 0644 ops/env/deploy.env.example /etc/blog/deploy.env
```

Replace all placeholders. Set SITE_IMAGE and CMS_IMAGE to reviewed registry digests. Set CMS_DATABASE_URL to a dedicated role owning author_cms, not the PostgreSQL administrator or an identity from a retired service. Set one random CMS_READ_TOKEN shared only by cms and the site server. Compose supplies the public HTTPS origins, SITE_URL from SITE_DOMAIN, and internal CMS URL. Outside Compose, set SITE_URL explicitly to the public root HTTP(S) origin. URI-encode database passwords. Environment files never enter Git, image builds or logs.

Create postgres, cms/media, backup-staging and caddy data/config/logs under BLOG_DATA_ROOT. The CMS media directory must be writable by UID/GID 1000. Protected source recovery archives remain separate from live service storage. The backup staging directory must be writable by the operations image user. Render Compose before starting any service:

```sh
docker compose --env-file /etc/blog/production.env -f deploy/compose.yaml config --quiet
docker compose --env-file /etc/blog/production.env -f deploy/compose.yaml build postgres caddy
docker compose --env-file /etc/blog/production.env -f deploy/compose.yaml up -d postgres
```

Before first CMS startup, create blog_cms and its schema in the configured database using the administrator and interactive psql password command described in [CMS setup](../../author-cms/README.md). Review actual role membership and inherited grants; it must not read legacy tables. CMS startup runs checksum-validated migrations as that role before serving requests. Do not grant superuser to repair a failed schema setup.

Set the owner password through stdin (never a command-line argument), then start the reviewed CMS/site/Caddy services. The CMS command below reads a password supplied through the caller's stdin:

```sh
docker compose --env-file /etc/blog/production.env -f deploy/compose.yaml up -d cms
docker compose --env-file /etc/blog/production.env -f deploy/compose.yaml exec -T cms node author-cms/scripts/manage.mjs owner --password-stdin
docker compose --env-file /etc/blog/production.env -f deploy/compose.yaml up -d site caddy
```

When migrating, follow [CMS cutover](cms-migration.md) instead of starting an empty CMS as the formal source. Verify actual running port mappings: only Caddy publishes host ports. Site and CMS run as node with read-only roots, a writable media bind mount only for CMS, and /tmp tmpfs.

## Site-only deployment with a restricted SSH key

For a registry deployment, [check the images locally](#local-image-checks), push the tested tags to GHCR and record their registry digests with `docker buildx imagetools inspect <tag> --format '{{.Manifest.Digest}}'`.

Install the dedicated public key using `ops/ssh/authorized_keys.example` and pin the verified VPS host key in the client's `known_hosts`. The deploy key restricts forwarding, PTY and shell access. Pass one allow-listed `ghcr.io/<owner>/<repository>@sha256:<64 lowercase hex>` site reference as the SSH command. Do not add an unrestricted duplicate key entry. For private packages, give the host account a read-only GHCR pull credential stored outside application backups.

Under flock, deploy-site.sh resolves the actual running site digest, starts a portless candidate, verifies process and content availability, and removes it before traffic replacement. It records previous/pending state atomically, recreates only site, reloads Caddy DNS, and checks public HTTPS. A failure after replacement restores the previous compatible site digest and exits nonzero. If rollback also fails, exit 70 retains pending-deploy.env for investigation. An idempotent digest request only smokes the live site. Cleanup is restricted to unused images in the configured repository and preserves current/previous digests.

The state directory uses 0700, files 0600; deploy.env must be root-owned and not group/world writable. Preserve pending state until the running digest and failure logs have been inspected. Deploy the recorded CMS digest in a separate reviewed maintenance window.

## CMS upgrades and rollback

Take a verified backup and record both running image digests and migration checksums. Ship additive SQL migrations first with compatible CMS code; do not edit an applied migration. Start the candidate against a disposable restored database/media clone before upgrading the real CMS. Startup refuses checksum drift or failed migrations. Verify login, draft save, image upload, publication, public reads and private media after the upgrade.

A code rollback must be compatible with the installed schema and preserve current content. A database rollback needs a clean restored target and reconciliation of all newer writes. Switching back to the old Directus database after new CMS writes is not an ordinary image rollback.

## Local image checks

Before building the release images, run `pnpm verify` with `CMS_TEST_DATABASE_URL` set to an isolated local PostgreSQL database whose name ends in `_test`.

```sh
sh scripts/validate-operations.sh
docker build --target runtime --tag blog-site:local .
docker build --target cms-runtime --tag blog-cms:local .
sh scripts/test-runtime-image.sh blog-site:local
sh scripts/test-cms-image.sh blog-cms:local
CMS_READ_TOKEN=isolated-inspection-token-32-characters sh scripts/assert-image-secret-free.sh blog-site:local
CMS_READ_TOKEN=isolated-inspection-token-32-characters sh scripts/assert-image-secret-free.sh blog-cms:local
```

For the infrastructure images, `sh scripts/test-infra-image.sh caddy` (also
`postgres` and `backup`) builds the shipping Compose target and prints its image
ID. Scan each ID with the same HIGH/CRITICAL gate as the two applications.

The CMS smoke creates its own isolated database/container/network, uses a non-superuser schema owner, proves legacy table reads denied, and tests CLI, login, Sharp upload and publication under read-only/non-root constraints. It does not contact production or modify existing containers.

Before an Internet launch, require the production audit and actual OCI high/critical
scan, then verify the deployed HTTPS canonical/OG/Twitter URLs, share.png,
robots.txt and dynamic sitemap.xml. Publish/rename/archive should change public
URLs and sitemap immediately; private media and archived aliases remain denied.
Local validation does not replace real-domain HTTPS, offsite restore, storage
monitoring and alert delivery acceptance.
