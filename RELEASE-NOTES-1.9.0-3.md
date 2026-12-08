# Podspine 1.9.0.3 for TOS 7

TOS 7 deb application package for [Podspine](https://github.com/schubydoo/podspine)
1.9.0: a self-hosted audiobook-to-podcast RSS server.

This is a resubmission of `1.9.0+2`. The version string now uses dotted numeric
form (`1.9.0.3`) because the catalogue ingestion service rejects a `+` in the
package version.

## Bundled executable

The package contains the unmodified upstream Podspine 1.9.0 static release
binary. It is the application itself, statically linked, and is shipped as the
upstream release publishes it.

| Architecture | Upstream asset | SHA-256 |
|---|---|---|
| x86_64 | `podspine-v1.9.0-linux-amd64` | `604e7a33283184c8db2a6328e26d0d9fb4d48b477215cc06d477477022bf65f9` |
| aarch64 | `podspine-v1.9.0-linux-arm64` | `ba90f0b4e9d7e0f99f304c85a5634150f2b3bbd68fa2d13b671ec3f3642121bd` |

Source: <https://github.com/schubydoo/podspine>, release `v1.9.0`. The package
adds only the TOS integration files (metadata, language file, icon, systemd
unit and `start.sh`).

## Assets

| Architecture | File | SHA-256 |
|---|---|---|
| x86_64 | `podspine_x86_64.deb` | `2b36fab8bafca3710a7152af6f4097ac5353a001a725b4f281d2fe0de356983a` |
| aarch64 | `podspine_aarch64.deb` | `58523733e34b0a419a8ed5dbd7fb4e023cb377b37945034b39b474941d50af26` |

A `SHA256SUMS` file is published with the release assets.

## Validation

x86_64 with the exact asset above, on a TOS 7 test system:

- Upgrade from `1.9.0+2` to `1.9.0.3`: package version refreshed, service
  active, HTTP 200, and the existing probe file and SQLite database were
  retained.
- Stop/start through the application manager: service inactive and HTTP
  unreachable after stop; active and HTTP 200 after start.
- Clean=false uninstall/reinstall: the probe file and SQLite database were
  retained; the service returned to active with HTTP 200 after reinstall.

aarch64: build and static validation only; no ARM hardware was available.

## License

Upstream Podspine is licensed under **AGPL-3.0**. Source:
<https://github.com/schubydoo/podspine>. The static binaries in this repository
are the upstream release assets (see `UPSTREAM` for versions and checksums).
This package distributes the upstream binary and only adds the TOS integration
files.
