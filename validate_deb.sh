#!/bin/bash
# Validate a TOS 7 ordinary (developer) single-package deb.
#
# Usage:
#   ./validate_deb.sh dist/demo-app_x86_64.deb
#   SELFTEST_TOOL=/path/TOSAppSelfTestingTool ./validate_deb.sh <deb>
set -euo pipefail

DEB="${1:-}"
if [ -z "$DEB" ] || [ ! -f "$DEB" ]; then
    echo "usage: $0 <package.deb>" >&2
    exit 2
fi

ERRORS=0
err() {
    echo "FAIL: $*" >&2
    ERRORS=$((ERRORS + 1))
}

TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT

if ! dpkg-deb -x "$DEB" "$TMP/root" 2>/dev/null; then
    echo "FAIL: cannot extract $DEB" >&2
    exit 1
fi
if ! dpkg-deb -e "$DEB" "$TMP/DEBIAN" 2>/dev/null; then
    echo "FAIL: cannot extract control files from $DEB" >&2
    exit 1
fi

CONFIG=$(find "$TMP/root/usr/local" -maxdepth 3 -type f -name config.ini 2>/dev/null | grep -v '/system_app_data/' | head -n1 || true)
if [ -z "$CONFIG" ]; then
    echo "FAIL: missing usr/local/<appid>/config.ini (metadata must not be at the deb root)" >&2
    exit 1
fi
APP_DIR=$(dirname "$CONFIG")
APPID=$(basename "$APP_DIR")

PKG=$(dpkg-deb -f "$DEB" Package 2>/dev/null || true)
VER=$(dpkg-deb -f "$DEB" Version 2>/dev/null || true)
ARCH=$(dpkg-deb -f "$DEB" Architecture 2>/dev/null || true)
DEPENDS=$(dpkg-deb -f "$DEB" Depends 2>/dev/null || true)
if [ -z "$DEPENDS" ]; then
    err 'control: Depends is empty'
fi

# --- config.ini / lang / icon checks (Python) ---
if ! APP_DIR="$APP_DIR" APPID="$APPID" PKG="$PKG" VER="$VER" ARCH="$ARCH" python3 - <<'PY'
import configparser
import json
import os
import re
import sys

app_dir = os.environ['APP_DIR']
appid = os.environ['APPID']
pkg = os.environ['PKG']
ver = os.environ['VER']
arch = os.environ['ARCH']
errors = []

def err(msg):
    print(f'FAIL: {msg}', file=sys.stderr)
    errors.append(msg)

try:
    cfg = json.load(open(os.path.join(app_dir, 'config.ini'), encoding='utf-8'))
except Exception as exc:
    print(f'FAIL: config.ini is not valid JSON: {exc}', file=sys.stderr)
    sys.exit(1)

required = ['id', 'icon', 'publisher', 'exec', 'version', 'help', 'category',
            'platform', 'application_type', 'user', 'system_id', 'package']
for key in required:
    if not cfg.get(key):
        err(f'config.ini: required field {key!r} is empty')

if cfg.get('id') != appid:
    err(f'config.ini: id {cfg.get("id")!r} != directory name {appid!r}')
if not re.fullmatch(r'[a-z][a-z0-9-]{0,49}', str(cfg.get('id', ''))):
    err('config.ini: id must match ^[a-z][a-z0-9-]{0,49}$')
if str(cfg.get('id', '')).startswith('tos'):
    err("config.ini: id must not start with the reserved 'tos' prefix")
if cfg.get('application_type') != 'deb':
    err('config.ini: application_type must be "deb"')
if cfg.get('application_source') == 'TOSSystemApplication':
    err('config.ini: application_source=TOSSystemApplication is a system app; '
        'this framework only packages ordinary/developer apps (usr/local/<id>)')
if cfg.get('recommend') is not False:
    err('config.ini: recommend must be false')
if len(cfg.get('category') or []) > 3:
    err('config.ini: at most 3 categories are allowed')
if cfg.get('user') in ('root', '0', 0):
    err('config.ini: user must not be root')
if not re.fullmatch(r'[A-Za-z0-9_.-]+', str(cfg.get('user', ''))):
    err('config.ini: user contains invalid characters')
group = str(cfg.get('group', '')).strip()
if group and not re.fullmatch(r'[A-Za-z0-9_.-]+', group):
    err('config.ini: group contains invalid characters')
if not re.fullmatch(r'\d+(\.\d+){0,3}', str(cfg.get('version', ''))):
    err('config.ini: version must be 1-4 numeric dot-separated segments without + (e.g. 1.9.0.3)')
if not re.fullmatch(r'[a-z0-9][a-z0-9+.-]+', str(cfg.get('package', ''))):
    err('config.ini: package is not a valid Debian package name')

has_type = 'type' in cfg
has_open = 'open_path' in cfg
if has_type and has_open:
    err('config.ini: type and open_path are mutually exclusive')
if cfg.get('type', '') == 'iframe' and cfg.get('open_path'):
    err('config.ini: iframe must not set open_path')

path = str(cfg.get('path', ''))
if cfg.get('type') == 'iframe':
    if path != f'/{appid}/':
        err(f'config.ini: iframe path must be /{appid}/, got {path!r}')
elif cfg.get('open_path') is True:
    if not (re.match(r'^http://\$\{ip\}:\d+', path) or path == f'/{appid}/'):
        err(f'config.ini: external-open path must be http://${{ip}}:<port> or /{appid}/, got {path!r}')
    if path == f'/{appid}/':
        nginx = os.path.join(app_dir, 'nginx', f'{appid}.conf')
        if not os.path.isfile(nginx):
            err(f'external-open .sock mode requires nginx/{appid}.conf')
elif path:
    err('config.ini: No-UI app must not set path')

expected_platform = {'amd64': 'x86_64', 'arm64': 'aarch64'}.get(arch)
if expected_platform is None:
    err(f'control: unsupported Architecture {arch!r}')
elif cfg.get('platform') != expected_platform:
    err(f'config.ini: platform {cfg.get("platform")!r} != architecture {expected_platform!r}')
if cfg.get('package') != pkg:
    err(f'config.ini: package {cfg.get("package")!r} != control Package {pkg!r}')
if cfg.get('version') != ver:
    err(f'config.ini: version {cfg.get("version")!r} != control Version {ver!r}')

system_id = str(cfg.get('system_id', ''))
if not re.fullmatch(r'[A-Za-z0-9:_.@-]+', system_id):
    err('config.ini: system_id contains invalid unit-name characters')
unit = os.path.join(app_dir, 'init.d', f'{system_id}.service')
if not os.path.isfile(unit):
    err(f'missing unit: init.d/{system_id}.service')
else:
    unit_text = open(unit, encoding='utf-8').read()
    unit_user = re.search(r'^User=(.+)$', unit_text, re.M)
    unit_group = re.search(r'^Group=(.+)$', unit_text, re.M)
    if unit_user and unit_user.group(1).strip() != str(cfg.get('user', '')):
        err(f'unit User={unit_user.group(1).strip()} != config.ini user={cfg.get("user")!r}')
    if unit_group:
        group = unit_group.group(1).strip()
        cfg_group = str(cfg.get('group', '')).strip()
        if group != 'allusers' and cfg_group != group:
            err(f'unit Group={group} requires config.ini group={group!r} '
                f'(found {cfg_group!r}); without it the platform creates the user '
                'with the allusers group and systemd fails with status 216/GROUP')
        if group == 'allusers' and cfg_group and cfg_group != 'allusers':
            err(f'unit Group=allusers but config.ini group={cfg_group!r}')
    if re.search(r'^PrivateTmp=(true|yes|1)$', unit_text, re.M | re.I) and '/var/api' in unit_text:
        err('unit sets PrivateTmp=true while using /var/api; /var/api is a symlink '
            'to /tmp/api and the private /tmp hides it (systemd 226/NAMESPACE)')

icon = str(cfg.get('icon', ''))
if icon != f'/images/icons/{appid}.svg':
    err(f'config.ini: icon must be /images/icons/{appid}.svg, got {icon!r}')
icon_path = os.path.join(app_dir, icon.lstrip('/'))
if not os.path.isfile(icon_path):
    err(f'missing icon file: {icon_path}')
else:
    if os.path.getsize(icon_path) > 50 * 1024:
        err(f'icon exceeds 50 KB: {icon_path}')
    head = open(icon_path, 'rb').read(512)
    if b'<svg' not in head:
        err(f'icon is not SVG: {icon_path}')

lang_path = os.path.join(app_dir, f'{appid}.lang')
if not os.path.isfile(lang_path):
    err(f'missing language file: {lang_path}')
else:
    raw = open(lang_path, 'rb').read()
    if raw.startswith(b'\xef\xbb\xbf'):
        err('app.lang: UTF-8 BOM is not allowed')
    if b'\r\n' in raw:
        err('app.lang: CRLF is not allowed')
    text = raw.decode('utf-8', errors='replace')
    if ';' in text:
        err('app.lang: half-width semicolon is not allowed (the catalogue treats it as a comment)')
    cp = configparser.ConfigParser(interpolation=None, strict=False)
    try:
        cp.read_string(text)
    except Exception as exc:
        err(f'app.lang: parse error: {exc}')
    else:
        sections = cp.sections()
        if len(sections) < 14:
            err(f'app.lang: expected at least 14 sections, got {len(sections)}')
        for section in sections:
            for key in ('name', 'auth', 'descript'):
                value = (cp.get(section, key, fallback='') or '').strip().strip('"').strip()
                if not value:
                    err(f'app.lang: [{section}] {key} is empty')
            note = (cp.get(section, 'release_note', fallback='') or '')
            if re.search(r'<(?!/br\s*/?>)', note):
                err(f'app.lang: [{section}] release_note may only use </br> HTML')

sys.exit(1 if errors else 0)
PY
then
    ERRORS=$((ERRORS + 1))
fi

# --- package content checks (shell) ---
CONTENT=$(dpkg-deb -c "$DEB")
for path in \
    "usr/local/$APPID/config.ini" \
    "usr/local/$APPID/$APPID.lang" \
    "usr/local/$APPID/init.d/$(python3 -c 'import json,sys;print(json.load(open(sys.argv[1])).get("system_id",""))' "$CONFIG").service"; do
    if ! echo "$CONTENT" | grep -q "\./$path$"; then
        err "missing package path: $path"
    fi
done

if echo "$CONTENT" | grep -Eq ' \./usr/local/system_app_data/| \./usr/www/| \./etc/| \./lib/systemd/system/'; then
    err 'package must not contain system-app paths (system_app_data, /usr/www, /etc, /lib/systemd/system)'
fi
if [ -d "$APP_DIR/webui" ]; then
    err 'package must not contain a raw webui/ directory (ship webui.bz2 instead)'
fi

# Maintainer scripts: 755, bash -n, no CRLF.
for script in preinst postinst prerm postrm; do
    file="$TMP/DEBIAN/$script"
    if [ ! -f "$file" ]; then
        err "missing DEBIAN/$script"
        continue
    fi
    mode=$(stat -c '%a' "$file")
    if [ "$mode" != "755" ]; then
        err "DEBIAN/$script mode is $mode, expected 755"
    fi
    if ! bash -n "$file" 2>/dev/null; then
        err "DEBIAN/$script has a syntax error"
    fi
    if grep -q $'\r' "$file"; then
        err "DEBIAN/$script contains CRLF"
    fi
done

# WebUI apps must ship webui.bz2 with an index.html.
IS_WEBUI=$(python3 - "$CONFIG" <<'PY'
import json, sys
c = json.load(open(sys.argv[1]))
print(1 if c.get('type') == 'iframe' or c.get('open_path') is True else 0)
PY
)
if [ "$IS_WEBUI" = "1" ]; then
    if [ ! -f "$APP_DIR/webui.bz2" ]; then
        err "WebUI app missing webui.bz2"
    elif ! tar -tf "$APP_DIR/webui.bz2" 2>/dev/null | grep -qE '(^|/)index\.html$'; then
        err "webui.bz2 does not contain index.html"
    fi
fi

# All text files: LF, no BOM.
while IFS= read -r -d '' f; do
    case "$f" in
        *.sh|*.py|*.ini|*.lang|*.service|*.conf)
            if [ "$(head -c 3 "$f" | od -An -tx1 | tr -d ' \n')" = "efbbbf" ]; then
                err "UTF-8 BOM found in $f"
            fi
            if grep -q $'\r' "$f"; then
                err "CRLF found in $f"
            fi
            ;;
        */bin/*)
            if head -c 2 "$f" 2>/dev/null | grep -q '#!'; then
                if grep -q $'\r' "$f"; then
                    err "CRLF found in script $f"
                fi
            fi
            ;;
    esac
done < <(find "$APP_DIR" -type f -print0)

# ELF architecture must match control.
while IFS= read -r -d '' f; do
    desc=$(file -b "$f" 2>/dev/null || true)
    case "$desc" in
        *ELF*x86-64*)
            if [ "$ARCH" != "amd64" ]; then
                err "x86-64 ELF in a $ARCH package: $f"
            fi
            ;;
        *ELF*ARM*aarch64*|*ELF*aarch64*)
            if [ "$ARCH" != "arm64" ]; then
                err "aarch64 ELF in a $ARCH package: $f"
            fi
            ;;
    esac
done < <(find "$APP_DIR" -type f -print0)

# Python bytecode caches must not be shipped.
if find "$APP_DIR" \( -name '__pycache__' -o -name '*.pyc' -o -name '*.pyo' \) -print -quit 2>/dev/null | grep -q .; then
    err 'package contains Python bytecode cache (__pycache__ / *.pyc / *.pyo)'
fi

# Optional external self-test tool.
if [ -n "${SELFTEST_TOOL:-}" ]; then
    if [ ! -x "$SELFTEST_TOOL" ]; then
        err "SELFTEST_TOOL is not executable: $SELFTEST_TOOL"
    elif ! "$SELFTEST_TOOL" -c "$DEB" >/tmp/selftest-$(basename "$DEB").log 2>&1; then
        err "TOSAppSelfTestingTool -c failed (see /tmp/selftest-$(basename "$DEB").log)"
    fi
fi

if [ "$ERRORS" -eq 0 ]; then
    echo "PASS: $DEB"
    exit 0
fi
echo "FAIL: $DEB ($ERRORS blocking check(s) failed)" >&2
exit 1
