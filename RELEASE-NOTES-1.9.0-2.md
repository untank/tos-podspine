# Podspine 1.9.0+2 for TOS 7

TOS 7 **deb** application package for [Podspine](https://github.com/schubydoo/podspine),
a self-hosted audiobook-to-podcast RSS server.

This is the first public package. Revision `+1` was an internal upgrade-test
artifact and is not published; `+2` is the validated release.

## Assets

| Architecture | File | SHA-256 |
|---|---|---|
| x86_64 | `podspine_x86_64.deb` | `d64a017bb3c249cd5c016a91143d42b04424f0b507034dcf673dac0cb161ad60` |
| aarch64 | `podspine_aarch64.deb` | `167d8b038c2ea2b2f8b07ba4490c56f0ef772d3f69a5758ae4fa097b0510a9eb` |

## Details

- Upstream binaries: Podspine 1.9.0 `linux-amd64` / `linux-arm64` static
  release binaries (verified against upstream `checksums.txt`).
- `application_type`: `deb`; `package` / `system_id` / `user`: `podspine`
- Access: port mode, `http://<NAS>:18094`
- Data: `/Volume1/@apps/podspine/data` (SQLite index)
- Media library: `/Volume1/@apps/podspine/library`
- Runtime user: `podspine` (non-root system user created by App Center)
- Runtime dependency: `ffmpeg` / `ffprobe` (preinstalled on TOS 7.1)

## First start

Install through App Center. Put audiobooks in
`/Volume1/@apps/podspine/library`, or symlink an existing folder there. Open
`http://<NAS>:18094`; the first scan of a large library can take several
minutes.

`start.sh` auto-detects the NAS LAN IP and sets `PODSPINE_BASE_URL`. To
override it, create `/usr/local/podspine/podspine.env` with
`PODSPINE_BASE_URL=http://<host>:18094`.

## Validation

- x86_64: TOS 7.1.0498-beta, App Center 1.1.0012. Full App Center lifecycle
  with the final `1.9.0+2` SHA-256:
  - install and cold start: service active, HTTP 200, process UID `podspine`;
  - stop/start: stop → inactive / port closed; start → active / HTTP 200;
  - upgrade from `1.9.0+1` to `1.9.0+2`: version refreshed, service active,
    SQLite and probe files retained;
  - clean=false uninstall: package/unit removed, `data` and `library` retained;
  - reinstall: service active, HTTP 200, data/library retained.
- aarch64: build and static validation only; no ARM hardware was available.

## Notes

- The web UI has no login. Feed URLs use capability URLs; treat them as
  secrets. Use a TLS-terminating reverse proxy before exposing it online.
- `clean=true` purge removes the SQLite index/logs but never the user's media
  library.
- Upstream is AGPL-3.0; the package ships the upstream static binary and adds
  only TOS integration files.

## License

Upstream Podspine is licensed under **AGPL-3.0**. Source:
<https://github.com/schubydoo/podspine>. Upstream release and checksums:
<https://github.com/schubydoo/podspine/releases/tag/v1.9.0>.
