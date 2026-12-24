# syntax=docker/dockerfile:1
# TVFable Server with FFmpeg in one small image. The program comes from the release downloads:
# https://github.com/iherdt/tvfable-server/releases

FROM alpine:3.25
ARG TARGETARCH
# A certain version, for example 0.1.0. Empty: the newest.
ARG TVFABLE_VERSION=""
# Only for tests: another place to take the packages from.
ARG TVFABLE_BASE_URL=""

RUN set -eu; \
    apk add --no-cache ffmpeg ca-certificates tzdata; \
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
    mkdir -p /recordings; \
    chown tvfable:tvfable /recordings

# Settings of the container are given as TVFABLE_ variables: the health check reads the port from TVFABLE_PORT.
ENV TVFABLE_RECORDINGS=/recordings \
    TVFABLE_PORT=8317

# The server does not need root. The numbers are the user and group made above.
USER 10001:10001
VOLUME /recordings
EXPOSE 8317

HEALTHCHECK --interval=30s --timeout=5s --start-period=10s --retries=3 \
    CMD wget -q -O /dev/null "http://127.0.0.1:${TVFABLE_PORT:-8317}/api/v1/info" || exit 1

ENTRYPOINT ["/usr/local/bin/tvfable-server"]
