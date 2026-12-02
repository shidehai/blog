#!/bin/sh
# Print the ID of the same infrastructure target that Compose builds.
set -eu
case "${1:-}" in caddy|postgres|backup) ;; *) echo 'Usage: test-infra-image.sh caddy|postgres|backup' >&2; exit 2 ;; esac
root=$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)
exec docker build --quiet --build-arg GOPROXY --target "$1" --file "$root/deploy/infra.Dockerfile" "$root"
