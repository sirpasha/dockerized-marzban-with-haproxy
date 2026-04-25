#!/bin/sh
set -eu
# HAProxy on :80 inside the container; Marzban (Uvicorn) on MARZBAN_HOST:UVICORN_PORT (default 127.0.0.1:8000).

export MARZBAN_HOST="${MARZBAN_HOST:-127.0.0.1}"

CFG="${HAPROXY_CFG_PATH:-/tmp/haproxy-marzban.cfg}"
/usr/local/bin/write-haproxy-cfg.sh "${CFG}"
haproxy -f "${CFG}" &

cd /code
alembic upgrade head || exit 1
exec python main.py
