# TVFable Server

TVFable Server is the recording server for the [TVFable](https://tvfable.app) apps. It runs on a
computer of yours that stays on. When you tap Record on a programme in the app, the app hands the
recording to the server. The server records the programme at its time and plays it back to the
apps, also while the recording is still running.

The server carries no channels and no content. It records only streams from the playlists you
added to the app, and the recordings stay on your disk.

Guide with pictures: <https://tvfable.app/server>

## Install

### macOS: the menu bar app

Download [TVFableServer-macos.zip](https://github.com/iherdt/tvfable-server/releases/latest/download/TVFableServer-macos.zip),
open it and move TVFable Server into your Applications folder. It runs on Apple silicon and Intel,
macOS 13 or later, and lives in the menu bar: click its icon to see the recordings and to set the
port, the recordings folder, a password and whether it starts when you log in. FFmpeg is inside,
and so is Comskip for finding advert breaks. The app is signed and checked by Apple. It installs new
versions by itself while nothing is being recorded or watched; you can turn that off in its settings.

Use either the app or the service below on one Mac, not both.

### macOS and Linux: one command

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
| `TVFABLE_SINGLE_FILE` | `1`: save each finished recording as a single file | not set |
| `TVFABLE_COMSKIP` | `1`: find the advert breaks of finished recordings (see below) | not set |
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

One container with FFmpeg and Comskip inside, built from the `Dockerfile` in this repository. Recordings go
into the `recordings` folder next to the compose file. The file uses the network of the host, so
that the apps find the server by themselves; this works on Linux. With Docker Desktop on a Mac or
on Windows, use the `ports` entry in the file instead and type the address of the computer into
the app. Name, password, port, the search for advert breaks and the single file are set under
`environment` in the file.

Update: `docker compose build --pull --no-cache && docker compose up -d`

### Packages

Every [release](https://github.com/iherdt/tvfable-server/releases) holds the program alone for
macOS and Linux, with a `SHA256SUMS` file. The program needs
[FFmpeg](https://ffmpeg.org) on the same computer. Start it with `tvfable-server --help` to see
all settings.

## Advert breaks

The server can look through each finished recording for advert breaks, so that the apps can skip
them. It uses [Comskip](https://github.com/erikkaashoek/Comskip) for this, a program of its own.
The menu bar app for macOS and the Docker image bring Comskip along: switch it on in the settings
of the app, or with `TVFABLE_COMSKIP: "1"` in the compose file. With the installer or a package,
Comskip must be on the computer (from the packages of your system or built from its source); then
set `TVFABLE_COMSKIP=1`, and `TVFABLE_COMSKIP_PATH` if the program is not on the `PATH`.

The search starts when a recording is done and takes a fraction of its length. How well it works
depends on the channel: it looks for black frames, silence and a missing channel logo. A break it
does not find is simply not skipped. The app marks the breaks on the seek bar and offers a Skip
button; skipping by itself is a setting of the app.

## Single file

A recording is written in pieces of a few seconds, so that you can watch it while it runs. With
`TVFABLE_SINGLE_FILE=1` (or the switch in the menu bar app) the server joins the pieces into one
`.ts` file once the recording is done, which is easier to copy or to open in another player.

## Connect the app

Open TVFable on a phone or tablet in the same network, tap Record on a programme in the guide (or
open Settings, then Recording) and pick the server from the list. If the list stays empty, type
the address of the computer and the port 8317.

## Good to know

- The server speaks plain HTTP and is made for your home network. Set a password, and do not open
  its port to the internet. To reach it from outside, turn on Connect from anywhere in the settings
  of the Mac app, or use a VPN into your home network.
- The stream is copied as it is, without encoding it again, so recording needs little processor
  time. One hour of an HD channel takes roughly 2 to 4 GB.
- The computer must be on from the start of a programme to its end. A recording that was
  interrupted is taken up again when the server is back and the programme is still on.

## Programs of others

The menu bar app for macOS carries FFmpeg (LGPL 2.1 or later) and Comskip (GPL 2) as separate
programs, each with its licence inside the app under `Contents/Resources/Licenses`. The Docker
image installs FFmpeg from Alpine Linux and builds Comskip from its source. The scripts that
build both for the Mac, and where their sources are, are in the folder
[`third-party`](third-party).

## Help

<https://tvfable.app/support>
