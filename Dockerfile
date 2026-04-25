ARG PYTHON_VERSION=3.12

FROM python:$PYTHON_VERSION-slim AS build

ENV PYTHONUNBUFFERED=1

WORKDIR /code

RUN apt-get update \
    && apt-get install -y --no-install-recommends build-essential curl unzip gcc python3-dev libpq-dev \
    && curl -L https://github.com/Gozargah/Marzban-scripts/raw/master/install_latest_xray.sh | bash \
    && rm -rf /var/lib/apt/lists/*

COPY ./requirements.txt /code/
RUN python3 -m pip install --upgrade pip setuptools \
    && pip install --no-cache-dir --upgrade -r /code/requirements.txt

FROM python:$PYTHON_VERSION-slim AS runtime

ENV PYTHON_LIB_PATH=/usr/local/lib/python${PYTHON_VERSION%.*}/site-packages
WORKDIR /code

RUN rm -rf $PYTHON_LIB_PATH/*

COPY --from=build $PYTHON_LIB_PATH $PYTHON_LIB_PATH
COPY --from=build /usr/local/bin /usr/local/bin
COPY --from=build /usr/local/share/xray /usr/local/share/xray

COPY . /code

RUN ln -s /code/marzban-cli.py /usr/bin/marzban-cli \
    && chmod +x /usr/bin/marzban-cli
# Skip `marzban-cli completion install` in the image: Typer writes to shell config
# paths that are missing or read-only during `docker build`, which breaks CI.

# Single image: HAProxy :80 + Marzban (for one-container hosts, e.g. Arvan)
FROM runtime AS all-in-one
RUN apt-get update \
    && apt-get install -y --no-install-recommends haproxy \
    && rm -rf /var/lib/apt/lists/*
COPY docker/haproxy/write-haproxy-cfg.sh /usr/local/bin/write-haproxy-cfg.sh
COPY docker/all-in-one/entrypoint.sh /usr/local/bin/stack-entrypoint.sh
RUN chmod +x /usr/local/bin/write-haproxy-cfg.sh /usr/local/bin/stack-entrypoint.sh
ENV MARZBAN_HOST=127.0.0.1
EXPOSE 80
ENTRYPOINT ["/usr/local/bin/stack-entrypoint.sh"]
CMD []

FROM runtime
CMD ["bash", "-c", "alembic upgrade head; python main.py"]
