#!/bin/sh
set -eu
test_dir=$(CDPATH= cd -- "$(dirname "$0")" && pwd)
repository_root=$(CDPATH= cd -- "$test_dir/../.." && pwd)
. "$test_dir/testlib.sh"
caddy=$repository_root/deploy/Caddyfile
compose=$repository_root/deploy/compose.yaml
assert_file_contains "$caddy" "/_next/static/*" "fingerprinted assets need immutable caching"
assert_file_contains "$caddy" "public, max-age=31536000, immutable" "code assets retain long caching"
assert_file_contains "$caddy" "private, no-store" "content and media must not retain withdrawn publications"
assert_file_contains "$caddy" "reverse_proxy cms:4322" "CMS domain must reach the custom application"
assert_file_contains "$caddy" "script-src 'self' 'unsafe-inline'" "Next hydration policy is explicit"
assert_file_contains "$compose" "CMS_INTERNAL_URL: http://cms:4322" "site reads internal published projections"
assert_file_contains "$compose" "CMS_READ_TOKEN:" "reader credential is injected only at runtime"
assert_file_contains "$compose" "target: /data/cms-media" "persistent media must be backed up"
infra=$repository_root/deploy/infra.Dockerfile
assert_file_contains "$infra" "FROM postgres:17.12-alpine3.23@sha256:" "database base stays pinned"
assert_file_contains "$infra" "FROM caddy:2.11.9-alpine@sha256:" "proxy base stays pinned"
assert_file_contains "$compose" "RESTORE_CMS_MEDIA_TARGET:" "restore includes actual CMS media"
if grep -Eq 'directus:|DIRECTUS_|GITHUB_DISPATCH' "$compose"; then
  fail_test "normal production topology must not depend on Directus"
fi
if grep -R -E 'docker (system|image|builder|volume) prune' "$repository_root/scripts" "$repository_root/docs/operations" >/dev/null; then
  fail_test "generic Docker prune must not be used"
fi
find "$repository_root/scripts" -maxdepth 1 -type f -name '*.sh' -print | while IFS= read -r script; do sh -n "$script"; done
pass_test "runtime CMS and operations contracts"
