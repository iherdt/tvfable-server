# TVFable Server

TVFable Server is the recording server for the [TVFable](https://tvfable.app) apps. It runs on a
computer of yours that stays on. When you tap Record on a programme in the app, the app hands the
recording to the server. The server records the programme at its time and plays it back to the
apps, also while the recording is still running.

The server carries no channels and no content. It records only streams from the playlists you
added to the app, and the recordings stay on your disk.

Guide with pictures: <https://tvfable.app/server>

## Install

### macOS and Linux

```sh
curl -fsSL https://tvfable.app/server/install.sh | sh
```

The script downloads the newest release for your system (macOS on Apple silicon and Intel; Linux
on x64, ARM64 and ARMv7), checks its checksum, installs FFmpeg when it is missing and sets the
server up as a service that starts by itself: a systemd service on Linux, a login item of your
user on macOS.

Settings can be given up front:

```sh
curl -fsSL https://tvfable.app/server/install.sh | TVFABLE_PASSWORD='choose-one' TVFABLE_RECORDINGS=/mnt/disk/tv sh
```

| Variable | Meaning | Default |
|---|---|---|
| `TVFABLE_RECORDINGS` | Folder for the recordings | `~/Movies/TVFable Recordings` on macOS, `/var/lib/tvfable-server/recordings` on Linux |
| `TVFABLE_PASSWORD` | Password the apps must send | none |
| `TVFABLE_NAME` | Name shown in the apps | the host name |
| `TVFABLE_PORT` | Port | `8317` |
| `TVFABLE_VERSION` | Install this release | the newest |
| `TVFABLE_NO_SERVICE` | `1`: install the program only | not set |

Later changes go into the settings file the script names at the end
(`/etc/tvfable-server.env` on Linux, `~/.config/tvfable-server/settings.env` on macOS); restart
the service after a change. Run the script again to update. Remove everything except your
recordings:

```sh
curl -fsSL https://tvfable.app/server/install.sh | sh -s uninstall
```

On macOS, a recordings folder on an external disk needs your permission for removable volumes
(System Settings, Privacy & Security, Files and Folders).

### Docker

```sh
mkdir tvfable-server && cd tvfable-server
curl -fsSLO https://tvfable.app/server/docker-compose.yml
docker compose up -d
```

One container with FFmpeg inside, built from the `Dockerfile` in this repository. Recordings go
into the `recordings` folder next to the compose file. The file uses the network of the host, so
that the apps find the server by themselves; this works on Linux. With Docker Desktop on a Mac or
on Windows, use the `ports` entry in the file instead and type the address of the computer into
the app. Name, password and port are set under `environment` in the file.

Update: `docker compose build --pull --no-cache && docker compose up -d`

### Packages

Every [release](https://github.com/iherdt/tvfable-server/releases) holds the program alone for
macOS and Linux, with a `SHA256SUMS` file. The program needs
[FFmpeg](https://ffmpeg.org) on the same computer. Start it with `tvfable-server --help` to see
all settings.

## Connect the app

Open TVFable on a phone or tablet in the same network, tap Record on a programme in the guide (or
open Settings, then Recording) and pick the server from the list. If the list stays empty, type
the address of the computer and the port 8317.

## Good to know

- The server speaks plain HTTP and is made for your home network. Set a password, and do not open
  its port to the internet; to reach it from outside, use a VPN into your home network.
- The stream is copied as it is, without encoding it again, so recording needs little processor
  time. One hour of an HD channel takes roughly 2 to 4 GB.
- The computer must be on from the start of a programme to its end. A recording that was
  interrupted is taken up again when the server is back and the programme is still on.

## Help

<https://tvfable.app/support>
