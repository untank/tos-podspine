# Podspine for TOS 7 · deb application

TOS 7 deb application package for [Podspine](https://github.com/schubydoo/podspine)
(package version `1.9.0.3`).

Podspine is a self-hosted audiobook-to-podcast RSS server. It scans an
audiobook library, turns each book's chapters into ordered podcast episodes,
and publishes a separate RSS feed per book. It supports chapter ordering
checks, cover art, MP3 folders, chapter sidecars, private capability-URL feeds,
and a one-tap subscribe page with per-app deep links and QR codes.

## Package

The deb payload lives under `usr/local/podspine/`:

```text
usr/local/podspine/
├── config.ini
├── podspine.lang
├── podspine.svg
├── start.sh
├── init.d/podspine.service
├── webui.bz2
└── bin/
    ├── x86_64/podspine
    └── aarch64/podspine
```

- `application_type`: `deb`
- `system_id` / `package` / `user` / `group`: `podspine`
- Access: port mode, `open_path` → `http://${ip}:18094`
- Data: `/Volume1/@apps/podspine/data`
- Media library: `/Volume1/@apps/podspine/library`
- Service user: `podspine` (non-root)

## Requirements

- TOS 7.1 (x86_64 or aarch64)
- `ffmpeg` / `ffprobe` on the host (TOS 7.1 provides them)
- Free host port `18094`

## Build

The upstream static binaries are already placed in `app/bin/<platform>/`.
To rebuild/replace them, download the matching assets from the upstream
release (see `UPSTREAM`) and verify their SHA-256 first.

```bash
./build_deb.sh x86_64
./build_deb.sh aarch64
```

Outputs: `dist/podspine_x86_64.deb`, `dist/podspine_aarch64.deb`.

## Install

Install through App Center (online or manual). The platform creates the
`podspine` system user; `postinst` creates `data`, `logs` and `library`
directories, and the systemd unit re-chowns them at every start.

Put audiobooks in `/Volume1/@apps/podspine/library`, or symlink an existing
folder there. Open `http://<NAS>:18094`; the first scan may take a few minutes
for a large library.

`start.sh` auto-detects the NAS LAN IP and sets `PODSPINE_BASE_URL` to
`http://<ip>:18094` (used to build feed and audio URLs). To override it, create
`/usr/local/podspine/podspine.env` with:

```text
PODSPINE_BASE_URL=http://<your-host>:18094
```

## Validation

- x86_64: the exact final `1.9.0.3` package is validated on a TOS 7 device
  through App Center before release: install/upgrade, cold start, service
  active, HTTP 200, stop/start, clean=false uninstall/reinstall with data
  retention. The result is recorded in `RELEASE-NOTES-1.9.0-3.md`.
- aarch64: build and static validation only; no ARM hardware was available.

## Notes

- The bundled executable is the unmodified upstream Podspine 1.9.0 static
  release binary. Origin and SHA-256:
  - x86_64: `podspine-v1.9.0-linux-amd64`,
    `604e7a33283184c8db2a6328e26d0d9fb4d48b477215cc06d477477022bf65f9`
  - aarch64: `podspine-v1.9.0-linux-arm64`,
    `ba90f0b4e9d7e0f99f304c85a5634150f2b3bbd68fa2d13b671ec3f3642121bd`
- The web UI has no login. Feed URLs use Podspine capability URLs; treat them
  as secrets. Use a TLS-terminating reverse proxy before exposing the service
  to the internet.
- The media library is user data and is not removed on purge; only the
  SQLite index/data and logs are removed on purge.
- The upstream binary is statically linked; the only runtime dependencies are
  `ffmpeg` / `ffprobe`.

## License

Upstream Podspine is licensed under **AGPL-3.0**. Source:
<https://github.com/schubydoo/podspine>. The static binaries in this repository
are the upstream signed release assets (see `UPSTREAM` for versions and
checksums). This package distributes the upstream binary and only adds the TOS
integration files.
