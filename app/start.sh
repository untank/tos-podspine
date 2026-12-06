#!/bin/sh
set -eu

PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin
export PATH

APP_ROOT=/usr/local/podspine

if [ -z "${PODSPINE_BASE_URL:-}" ]; then
    IP=$(ip route get 1.1.1.1 2>/dev/null | awk '{for (i = 1; i <= NF; i++) if ($i == "src") { print $(i + 1); exit }}')
    if [ -z "${IP:-}" ]; then
        IP=$(hostname -I 2>/dev/null | awk '{print $1}')
    fi
    if [ -z "${IP:-}" ]; then
        IP=127.0.0.1
    fi
    PODSPINE_BASE_URL="http://${IP}:18094"
    export PODSPINE_BASE_URL
fi

exec "$APP_ROOT/bin/podspine"
