FROM postgres:17.12-alpine3.23@sha256:57a828ad76b719bbed499fc30f71754bbe37d78c8c4c990a1a2096380b8d7ca5 AS postgres
# The official entrypoint uses gosu only to exec itself as the postgres user.
RUN apk add --no-cache --upgrade 'libcrypto3>=3.5.10-r0' 'libssl3>=3.5.10-r0' 'libxml2>=2.13.9-r2' su-exec=0.3-r0 \
    && grep -Fq 'exec gosu postgres ' /usr/local/bin/docker-entrypoint.sh \
    && sed -i 's/exec gosu postgres /exec su-exec postgres /' /usr/local/bin/docker-entrypoint.sh \
    && rm /usr/local/bin/gosu

FROM golang:1.27.4-alpine3.23@sha256:f70850ef6ce341e8b6427f677049145d63c0b7ce002d4d7e3d464828b1b96dcd AS restic
ARG GOPROXY
RUN --mount=type=cache,target=/go/pkg/mod --mount=type=cache,target=/root/.cache/go-build \
    CGO_ENABLED=0 GOBIN=/out go install -trimpath -ldflags='-s -w' github.com/restic/restic/cmd/restic@v0.20.0

FROM postgres AS backup
RUN apk add --no-cache ca-certificates jq openssh-client \
    && addgroup -g 1000 backup \
    && adduser -D -u 1000 -G backup backup
COPY --from=restic /out/restic /usr/local/bin/restic
COPY --chmod=0555 scripts/backup.sh /usr/local/bin/blog-backup
COPY --chmod=0555 scripts/restore.sh /usr/local/bin/blog-restore
COPY --chmod=0555 scripts/restic-maintenance.sh /usr/local/bin/restic-maintenance
ENV HOME=/home/backup
ENV RESTIC_CACHE_DIR=/tmp/restic-cache
USER backup
ENTRYPOINT ["/usr/local/bin/blog-backup"]
