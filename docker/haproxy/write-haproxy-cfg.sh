#!/bin/sh
# Writes HAProxy HTTP config to $1 (first argument). Shared by the HAProxy
# sidecar image and the all-in-one Marzban+HAProxy image.
set -eu

CFG="${1:?output config path required}"

MARZBAN_HOST="${MARZBAN_HOST:-marzban}"
UVICORN_PORT="${UVICORN_PORT:-8000}"
HAPROXY_XRAY_FALLBACK_PORT="${HAPROXY_XRAY_FALLBACK_PORT:-11000}"
HAPROXY_PATH_LW="${HAPROXY_PATH_LW:-/lw}"
HAPROXY_PATH_MW="${HAPROXY_PATH_MW:-/mw}"
HAPROXY_PATH_TW="${HAPROXY_PATH_TW:-/tw}"

EXTRA_BLOCK=""
EXTRA_BACKEND_BLOCK=""
if [ -n "${HAPROXY_EXTRA_PATH:-}" ] && [ -n "${HAPROXY_EXTRA_PORT:-}" ]; then
  EXTRA_BLOCK="
  acl acl_extra path_beg ${HAPROXY_EXTRA_PATH}
  use_backend be_extra if acl_extra"

  EXTRA_BACKEND_BLOCK="
backend be_extra
  mode http
  option forwardfor
  http-request set-header X-Forwarded-Port %[dst_port]
  timeout connect 10s
  timeout server 1h
  timeout tunnel 1h
  server extra1 ${MARZBAN_HOST}:${HAPROXY_EXTRA_PORT} check inter 5s rise 2 fall 3"
fi

XRAY_BLOCK=""
XRAY_BACKEND_BLOCK=""
if [ -n "${HAPROXY_XRAY_FALLBACK_PORT}" ] && [ "${HAPROXY_XRAY_FALLBACK_PORT}" != "0" ]; then
  XRAY_BLOCK="
  acl acl_xray_lw path_beg ${HAPROXY_PATH_LW}
  acl acl_xray_mw path_beg ${HAPROXY_PATH_MW}
  acl acl_xray_tw path_beg ${HAPROXY_PATH_TW}
  use_backend be_xray_fallback if acl_xray_lw or acl_xray_mw or acl_xray_tw"

  XRAY_BACKEND_BLOCK="
backend be_xray_fallback
  mode http
  option forwardfor
  http-request set-header X-Forwarded-Port %[dst_port]
  timeout connect 10s
  timeout server 1h
  timeout tunnel 1h
  server xray1 ${MARZBAN_HOST}:${HAPROXY_XRAY_FALLBACK_PORT} check inter 5s rise 2 fall 3"
fi

cat > "${CFG}" <<EOF
global
  log stdout format raw local0 notice
  maxconn 4096

defaults
  log global
  mode http
  option httplog
  option dontlognull
  option forwardfor except 127.0.0.0/8
  timeout connect 10s
  timeout client  1h
  timeout server  1h
  timeout http-request 10s
  timeout http-keep-alive 10s

frontend fe_http
  bind *:80
  http-request set-header X-Forwarded-Proto http
  http-request set-header X-Forwarded-Port %[dst_port]
${EXTRA_BLOCK}
${XRAY_BLOCK}
  default_backend be_marzban

backend be_marzban
  mode http
  option forwardfor
  http-request set-header X-Forwarded-Port %[dst_port]
  timeout connect 10s
  timeout server 1h
  timeout tunnel 1h
  server marzban1 ${MARZBAN_HOST}:${UVICORN_PORT} check inter 5s rise 2 fall 3
${EXTRA_BACKEND_BLOCK}
${XRAY_BACKEND_BLOCK}
EOF
