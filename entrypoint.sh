#!/usr/bin/env bash
# Starts API, console and nginx inside one container and forwards signals to all of them.

set -uo pipefail

normalize_url() {
    case "$1" in
        http://*|https://*) printf '%s' "$1" ;;
        *) printf 'http://%s' "$1" ;;
    esac
}

# One public URL is enough: the console talks to the API through the same nginx
# port, so there is no CORS dance and no second host to configure.
export API_BASE_URL="$(normalize_url "${API_BASE_URL:-http://localhost:3000}")"
export CONSOLE_BASE_URL="$(normalize_url "${CONSOLE_BASE_URL:-$API_BASE_URL}")"
export NUXT_PUBLIC_API_BASE_URL="${NUXT_PUBLIC_API_BASE_URL:-$API_BASE_URL}"
export NUXT_PUBLIC_CONSOLE_BASE_URL="${NUXT_PUBLIC_CONSOLE_BASE_URL:-$CONSOLE_BASE_URL}"
export NUXT_PUBLIC_ALLOW_ACCOUNT_CREATION="${NUXT_PUBLIC_ALLOW_ACCOUNT_CREATION:-${ALLOW_ACCOUNT_CREATION:-false}}"

# Superset workspaces legitimately use localhost:<port>, so this is informational
# there. On a remote host it is the most common reason for a blank console.
case "$API_BASE_URL" in
    *localhost*|*127.0.0.1*)
        echo "INFO: API_BASE_URL=$API_BASE_URL is loopback; reachable from this machine only." >&2
        ;;
esac
if [ -z "${ADMIN_PASSWORD:-}" ]; then
    echo "WARNING: ADMIN_PASSWORD is empty. Set a real password in .env before first boot." >&2
fi

export NODE_ENV=production
export NITRO_HOST=127.0.0.1
export NITRO_PORT="${INTERNAL_CONSOLE_PORT:-3000}"
API_PORT="${INTERNAL_API_PORT:-3001}"

mkdir -p /tmp/nginx/{client_body,proxy,fastcgi,uwsgi,scgi}

pids=()
stop_all() {
    trap - TERM INT EXIT
    for pid in "${pids[@]}"; do
        kill "$pid" 2>/dev/null || true
    done
    wait 2>/dev/null || true
}
trap stop_all TERM INT EXIT

node /app/console/.output/server/index.mjs &
pids+=($!)

/app/Alarik serve --env production --hostname 127.0.0.1 --port "$API_PORT" &
pids+=($!)

/usr/sbin/nginx -c /etc/nginx/nginx.conf -g 'daemon off;' &
pids+=($!)

wait -n "${pids[@]}"
status=$?
stop_all
exit "$status"
