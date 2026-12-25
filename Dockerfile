# syntax=docker/dockerfile:1
# TVFable Server with FFmpeg in one small image. The program comes from the release downloads:
# https://github.com/iherdt/tvfable-server/releases

# Comskip finds advert breaks in finished recordings. It is built here from its source.
FROM alpine:3.25 AS comskip
# The commit of https://github.com/erikkaashoek/Comskip this image was tested with.
ARG COMSKIP_COMMIT=9d10ec8e126b207e1eed3ddea550c6add48c4241
RUN set -eu; \
    apk add --no-cache build-base autoconf automake libtool pkgconf git ffmpeg-dev argtable2-dev; \
    git clone https://github.com/erikkaashoek/Comskip /src; \
    cd /src; \
    git checkout -q "$COMSKIP_COMMIT"; \
    ./autogen.sh; \
    ./configure; \
    make -j"$(nproc)" comskip; \
    strip comskip

FROM alpine:3.25
ARG TARGETARCH
# A certain version, for example 0.1.0. Empty: the newest.
ARG TVFABLE_VERSION=""
# Only for tests: another place to take the packages from.
ARG TVFABLE_BASE_URL=""

RUN set -eu; \
    apk add --no-cache ffmpeg ca-certificates tzdata su-exec argtable2; \
    case "${TARGETARCH:-$(uname -m)}" in \
      amd64|x86_64) package=tvfable-server-linux-x64.tar.gz ;; \
      arm64|aarch64) package=tvfable-server-linux-arm64.tar.gz ;; \
      arm|armv7l) package=tvfable-server-linux-armv7.tar.gz ;; \
      *) echo "no package for this processor" >&2; exit 1 ;; \
    esac; \
    releases=https://github.com/iherdt/tvfable-server/releases; \
    if [ -n "$TVFABLE_BASE_URL" ]; then base=$TVFABLE_BASE_URL; \
    elif [ -n "$TVFABLE_VERSION" ]; then base=$releases/download/v$TVFABLE_VERSION; \
    else base=$releases/latest/download; fi; \
    cd /tmp; \
    wget -q -O "$package" "$base/$package"; \
    wget -q -O SHA256SUMS "$base/SHA256SUMS"; \
    grep " $package\$" SHA256SUMS | sha256sum -c -; \
    tar -xzf "$package" tvfable-server; \
    install -m 755 tvfable-server /usr/local/bin/tvfable-server; \
    rm -f "$package" SHA256SUMS tvfable-server; \
    addgroup -S -g 10001 tvfable; \
    adduser -S -D -H -u 10001 -G tvfable tvfable; \
    mkdir -p /recordings /config; \
    chown tvfable:tvfable /recordings /config; \
    chmod 700 /config

COPY --from=comskip /src/comskip /usr/local/bin/comskip
COPY --from=comskip /src/LICENSE /usr/share/licenses/comskip/LICENSE

# Settings of the container are given as TVFABLE_ variables: the health check reads the port from TVFABLE_PORT.
ENV TVFABLE_RECORDINGS=/recordings \
    TVFABLE_ANYWHERE_DIR=/config \
    TVFABLE_PORT=8317

# The server does not run as root. The container starts as root only to make sure the recordings
# folder and the one for the key can be written (a folder Docker creates for a volume belongs to root), then it becomes the
# user made above. Started with another user ("user:" in the compose file), it runs as that user.
COPY --chmod=755 <<'EOF' /usr/local/bin/tvfable-entrypoint
#!/bin/sh
if [ "$(id -u)" = 0 ]; then
  for dir in "${TVFABLE_RECORDINGS:-/recordings}" "${TVFABLE_ANYWHERE_DIR:-/config}"; do
    mkdir -p "$dir"
    if ! su-exec tvfable test -w "$dir"; then
      chown tvfable:tvfable "$dir" || echo "tvfable-server: the folder $dir cannot be written" >&2
    fi
  done
  exec su-exec tvfable /usr/local/bin/tvfable-server "$@"
fi
exec /usr/local/bin/tvfable-server "$@"
EOF
# /config is for the key and the list of devices of "Connect from anywhere". Never share it.
VOLUME /recordings /config
EXPOSE 8317

HEALTHCHECK --interval=30s --timeout=5s --start-period=10s --retries=3 \
    CMD wget -q -O /dev/null "http://127.0.0.1:${TVFABLE_PORT:-8317}/api/v1/info" || exit 1

ENTRYPOINT ["/usr/local/bin/tvfable-entrypoint"]
