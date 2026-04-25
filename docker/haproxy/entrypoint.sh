#!/bin/sh
set -eu

CFG="${HAPROXY_CFG_PATH:-/usr/local/etc/haproxy/haproxy.cfg}"

/usr/local/bin/write-haproxy-cfg.sh "${CFG}"
exec haproxy -f "${CFG}"
