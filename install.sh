#!/bin/sh
# TVFable Server: installer for macOS and Linux.
#
#   curl -fsSL https://tvfable.app/server/install.sh | sh
#
# It puts the program into /usr/local/bin, gets FFmpeg where it can, and sets the server up as a
# service that starts with the computer. Run it again to update. Settings can be given up front:
#
#   curl -fsSL https://tvfable.app/server/install.sh | TVFABLE_PASSWORD='secret' TVFABLE_RECORDINGS=/mnt/disk/tv sh
#
#   TVFABLE_RECORDINGS   folder for the recordings
#   TVFABLE_PASSWORD     password the apps must send (default: none)
#   TVFABLE_NAME         name shown in the apps (default: the host name)
#   TVFABLE_PORT         port (default: 8317)
#   TVFABLE_SINGLE_FILE=1  save each finished recording as a single file (0 turns it off again)
#   TVFABLE_COMSKIP=1    find the advert breaks of finished recordings; needs Comskip on this computer
#   TVFABLE_VERSION      a certain version instead of the newest, for example 0.1.0
#   TVFABLE_NO_SERVICE=1 only install the program
#   TVFABLE_USER         Linux: the user the service runs as
#
# Remove it again with:  sh install.sh uninstall   (recordings and settings stay)
set -eu

LABEL=app.tvfable.server
BIN_DIR=${TVFABLE_BIN_DIR:-/usr/local/bin}
BIN=$BIN_DIR/tvfable-server
UNIT=/etc/systemd/system/tvfable-server.service
RELEASES=https://github.com/iherdt/tvfable-server/releases
if [ -n "${TVFABLE_BASE_URL:-}" ]; then BASE=$TVFABLE_BASE_URL
elif [ -n "${TVFABLE_VERSION:-}" ]; then BASE=$RELEASES/download/v$TVFABLE_VERSION
else BASE=$RELEASES/latest/download; fi

say() { printf '%s\n' "$*"; }
fail() { printf 'TVFable Server: %s\n' "$*" >&2; exit 1; }
have() { command -v "$1" >/dev/null 2>&1; }
as_root() {
  if [ "$(id -u)" = 0 ]; then "$@"
  elif have sudo; then sudo "$@"
  else fail "this step needs root rights and there is no sudo: $*"; fi
}
fetch() { # link file
  if have curl; then curl -fsSL "$1" -o "$2"
  elif have wget; then wget -q -O "$2" "$1"
  else fail "curl or wget is needed"; fi
}
sha256() {
  if have sha256sum; then sha256sum "$1" | cut -d' ' -f1
  elif have shasum; then shasum -a 256 "$1" | cut -d' ' -f1
  else fail "sha256sum or shasum is needed to check the download"; fi
}

case "$(uname -s)" in
  Darwin) SYSTEM=macos; PACKAGE=tvfable-server-macos-universal.zip ;;
  Linux)
    SYSTEM=linux
    case "$(uname -m)" in
      x86_64|amd64) PACKAGE=tvfable-server-linux-x64.tar.gz ;;
      aarch64|arm64) PACKAGE=tvfable-server-linux-arm64.tar.gz ;;
      armv7l|armv7) PACKAGE=tvfable-server-linux-armv7.tar.gz ;;
      *) fail "no package for this processor: $(uname -m)" ;;
    esac ;;
  *) fail "this installer is for macOS and Linux. Windows: see https://tvfable.app/server" ;;
esac

if [ "$SYSTEM" = macos ]; then
  SETTINGS=$HOME/.config/tvfable-server/settings.env
  PLIST=$HOME/Library/LaunchAgents/$LABEL.plist
else
  SETTINGS=/etc/tvfable-server.env
fi

# ---------- uninstall ----------
if [ "${1:-}" = uninstall ]; then
  if [ "$SYSTEM" = macos ]; then
    launchctl bootout "gui/$(id -u)/$LABEL" 2>/dev/null || true
    rm -f "$PLIST"
  elif [ -f "$UNIT" ]; then
    as_root systemctl disable --now tvfable-server 2>/dev/null || true
    as_root rm -f "$UNIT"
    as_root systemctl daemon-reload 2>/dev/null || true
  fi
  if [ -f "$BIN" ]; then
    if [ -w "$BIN_DIR" ]; then rm -f "$BIN"; else as_root rm -f "$BIN"; fi
  fi
  say "TVFable Server is removed. Your recordings and $SETTINGS are left in place."
  exit 0
fi

# ---------- the program ----------
WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT
HERE=$(cd "$(dirname "$0")" 2>/dev/null && pwd || echo .)
if [ -f "$HERE/tvfable-server" ] && [ -z "${TVFABLE_BASE_URL:-}${TVFABLE_VERSION:-}" ]; then
  # Run from an unpacked package: use the program next to this script.
  cp "$HERE/tvfable-server" "$WORK/tvfable-server"
else
  say "Getting TVFable Server ($PACKAGE)..."
  fetch "$BASE/$PACKAGE" "$WORK/$PACKAGE"
  fetch "$BASE/SHA256SUMS" "$WORK/SHA256SUMS"
  WANT=$(awk -v f="$PACKAGE" '$2 == f || $2 == "*" f {print $1}' "$WORK/SHA256SUMS")
  [ -n "$WANT" ] || fail "the list of checksums does not name $PACKAGE"
  [ "$(sha256 "$WORK/$PACKAGE")" = "$WANT" ] || fail "the download is damaged (checksum differs). Try again."
  case "$PACKAGE" in
    *.zip) have unzip || fail "unzip is needed"; unzip -q -o "$WORK/$PACKAGE" -d "$WORK" ;;
    *) tar -xzf "$WORK/$PACKAGE" -C "$WORK" ;;
  esac
fi
chmod 755 "$WORK/tvfable-server"
VERSION=$("$WORK/tvfable-server" --version 2>/dev/null | awk '{print $NF}') || true
[ -n "${VERSION:-}" ] || fail "the program does not run on this computer"

if [ -d "$BIN_DIR" ] && [ -w "$BIN_DIR" ]; then
  cp "$WORK/tvfable-server" "$BIN.new" && mv -f "$BIN.new" "$BIN"
elif mkdir -p "$BIN_DIR" 2>/dev/null && [ -w "$BIN_DIR" ]; then
  cp "$WORK/tvfable-server" "$BIN.new" && mv -f "$BIN.new" "$BIN"
else
  say "Installing into $BIN_DIR (asks for your password)..."
  as_root mkdir -p "$BIN_DIR"
  as_root cp "$WORK/tvfable-server" "$BIN.new"
  as_root chmod 755 "$BIN.new"
  as_root mv -f "$BIN.new" "$BIN"
fi
say "TVFable Server $VERSION is in $BIN"

# ---------- FFmpeg ----------
if ! have ffmpeg && [ "${TVFABLE_SKIP_FFMPEG:-}" != 1 ]; then
  say "FFmpeg, which does the recording, is missing. Getting it..."
  if [ "$SYSTEM" = macos ]; then
    if have brew; then brew install ffmpeg || true; fi
  elif have apt-get; then as_root apt-get update -qq && as_root apt-get install -y -qq ffmpeg || true
  elif have dnf; then as_root dnf install -y ffmpeg || as_root dnf install -y ffmpeg-free || true
  elif have pacman; then as_root pacman -S --noconfirm --needed ffmpeg || true
  elif have zypper; then as_root zypper --non-interactive install ffmpeg || true
  elif have apk; then as_root apk add --no-cache ffmpeg || true
  fi
fi
FFMPEG=$(command -v ffmpeg 2>/dev/null || true)
if [ -z "$FFMPEG" ]; then
  say ""
  say "FFmpeg is still missing. The server runs, but it records only once FFmpeg is installed:"
  if [ "$SYSTEM" = macos ]; then say "  install Homebrew from https://brew.sh, then run: brew install ffmpeg"
  else say "  install the package \"ffmpeg\" with the package manager of your system"; fi
  say "Then run this installer again."
  say ""
fi

[ "${TVFABLE_NO_SERVICE:-}" = 1 ] && { say "Start it with: tvfable-server --recordings <folder>"; exit 0; }

# ---------- settings ----------
# One line per setting, KEY='value'. Values given now replace the ones in the file; the rest stays.
quote() {
  case "$1" in *\'*) fail "a setting must not contain a single quote (')" ;; esac
  printf "'%s'" "$1"
}
NEW=$WORK/settings.env
if [ "$SYSTEM" = macos ]; then
  [ -f "$SETTINGS" ] && cp "$SETTINGS" "$NEW"
else
  as_root test -f "$SETTINGS" && as_root cat "$SETTINGS" > "$NEW"
fi
[ -f "$NEW" ] || : > "$NEW"
setting() { # key value
  grep -v "^$1=" "$NEW" > "$NEW.tmp" || true
  printf '%s=%s\n' "$1" "$(quote "$2")" >> "$NEW.tmp"
  mv "$NEW.tmp" "$NEW"
}
current() { sed -n "s/^$1='\\(.*\\)'\$/\\1/p" "$NEW" | tail -1; }

if [ "$SYSTEM" = linux ]; then
  RUN_AS=${TVFABLE_USER:-${SUDO_USER:-$(id -un)}}
  if [ "$RUN_AS" = root ]; then
    RUN_AS=tvfable
    if ! id tvfable >/dev/null 2>&1; then
      if have useradd; then as_root useradd --system --home-dir /var/lib/tvfable-server --shell /usr/sbin/nologin tvfable
      else as_root adduser -S -D -H -h /var/lib/tvfable-server tvfable; fi
    fi
    DEFAULT_RECORDINGS=/var/lib/tvfable-server/recordings
  else
    DEFAULT_RECORDINGS=$(eval echo "~$RUN_AS")/tvfable-recordings
  fi
else
  DEFAULT_RECORDINGS="$HOME/Movies/TVFable Recordings"
fi

[ -n "${TVFABLE_RECORDINGS:-}" ] && setting TVFABLE_RECORDINGS "$TVFABLE_RECORDINGS"
[ -n "$(current TVFABLE_RECORDINGS)" ] || setting TVFABLE_RECORDINGS "$DEFAULT_RECORDINGS"
[ -n "${TVFABLE_PASSWORD:-}" ] && setting TVFABLE_PASSWORD "$TVFABLE_PASSWORD"
[ -n "${TVFABLE_NAME:-}" ] && setting TVFABLE_NAME "$TVFABLE_NAME"
[ -n "${TVFABLE_PORT:-}" ] && setting TVFABLE_PORT "$TVFABLE_PORT"
[ -n "${TVFABLE_SINGLE_FILE:-}" ] && setting TVFABLE_SINGLE_FILE "$TVFABLE_SINGLE_FILE"
[ -n "${TVFABLE_COMSKIP:-}" ] && setting TVFABLE_COMSKIP "$TVFABLE_COMSKIP"
[ -n "${TVFABLE_COMSKIP_PATH:-}" ] && setting TVFABLE_COMSKIP_PATH "$TVFABLE_COMSKIP_PATH"
[ -n "$FFMPEG" ] && setting TVFABLE_FFMPEG "$FFMPEG"
RECORDINGS=$(current TVFABLE_RECORDINGS)
PORT=$(current TVFABLE_PORT); PORT=${PORT:-8317}

# ---------- the service ----------
if [ "$SYSTEM" = macos ]; then
  mkdir -p "$(dirname "$SETTINGS")" "$RECORDINGS" "$HOME/Library/LaunchAgents" "$HOME/Library/Logs"
  cp "$NEW" "$SETTINGS" && chmod 600 "$SETTINGS"
  cat > "$PLIST" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>Label</key><string>$LABEL</string>
  <key>ProgramArguments</key>
  <array>
    <string>/bin/sh</string>
    <string>-c</string>
    <string>set -a; . "\$HOME/.config/tvfable-server/settings.env"; exec "$BIN"</string>
  </array>
  <key>RunAtLoad</key><true/>
  <key>KeepAlive</key><true/>
  <key>StandardOutPath</key><string>$HOME/Library/Logs/tvfable-server.log</string>
  <key>StandardErrorPath</key><string>$HOME/Library/Logs/tvfable-server.log</string>
</dict>
</plist>
PLIST
  launchctl bootout "gui/$(id -u)/$LABEL" 2>/dev/null || true
  if ! launchctl bootstrap "gui/$(id -u)" "$PLIST" 2>/dev/null; then
    say "The service could not be started from here. It starts at your next login, or start it now with:"
    say "  launchctl bootstrap gui/$(id -u) \"$PLIST\""
  fi
  LOG="$HOME/Library/Logs/tvfable-server.log"
  ADDRESS=$(ipconfig getifaddr en0 2>/dev/null || ipconfig getifaddr en1 2>/dev/null || true)
elif have systemctl && [ -d /run/systemd/system ]; then
  as_root mkdir -p "$RECORDINGS"
  as_root chown "$RUN_AS" "$RECORDINGS" 2>/dev/null || true
  as_root cp "$NEW" "$SETTINGS" && as_root chmod 600 "$SETTINGS"
  cat > "$WORK/unit" <<UNIT
[Unit]
Description=TVFable Server
Documentation=https://tvfable.app/server
After=network-online.target
Wants=network-online.target

[Service]
User=$RUN_AS
EnvironmentFile=$SETTINGS
ExecStart=$BIN
Restart=always
RestartSec=5
TimeoutStopSec=20

[Install]
WantedBy=multi-user.target
UNIT
  as_root cp "$WORK/unit" "$UNIT"
  as_root systemctl daemon-reload
  as_root systemctl enable tvfable-server >/dev/null 2>&1
  as_root systemctl restart tvfable-server
  LOG="journalctl -u tvfable-server"
  ADDRESS=$(hostname -I 2>/dev/null | awk '{print $1}' || true)
else
  say "This system has no systemd, so no service was set up. Start the server with:"
  say "  tvfable-server --recordings \"$RECORDINGS\""
  exit 0
fi

# ---------- done ----------
i=0
while [ $i -lt 10 ]; do
  if have curl && curl -fsS -m 2 "http://127.0.0.1:$PORT/api/v1/info" >/dev/null 2>&1; then UP=1; break; fi
  i=$((i + 1)); sleep 1
done
say ""
if [ "${UP:-}" = 1 ]; then say "TVFable Server is running."
else say "TVFable Server is set up. It does not answer yet; the log says why: $LOG"; fi
say "  Recordings: $RECORDINGS"
say "  Settings:   $SETTINGS"
say "  Address:    ${ADDRESS:-this computer}, port $PORT"
[ -n "$(current TVFABLE_PASSWORD)" ] || say "  No password is set. Anyone in your network can use the server; set TVFABLE_PASSWORD to change that."
say ""
say "Now open TVFable on your phone, tap Record on a programme and pick this server."
