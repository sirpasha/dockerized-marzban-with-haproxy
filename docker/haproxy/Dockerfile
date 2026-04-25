FROM haproxy:3.0-alpine

COPY write-haproxy-cfg.sh /usr/local/bin/write-haproxy-cfg.sh
COPY entrypoint.sh /entrypoint.sh
RUN chmod +x /usr/local/bin/write-haproxy-cfg.sh /entrypoint.sh

ENTRYPOINT ["/entrypoint.sh"]
