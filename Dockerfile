# EKOS on BIRD — a CPU-only image: the EKOS binary (a static Linux build from its public release,
# checked against its SHA-256) and this repository's run script. No GPU, no Python, no model
# weights: the model is Claude Haiku 5.5 behind an API.
#
#   docker build -t ekos-bird .
#   docker run --rm -e OPENCODE_API_KEY \
#     -v /path/to/test.json:/in/test.json:ro -v /path/to/test_databases:/in/dbs:ro \
#     -v "$PWD/output":/out ekos-bird /in/test.json /in/dbs /out
FROM debian:bookworm-slim

ARG EKOS_VERSION=1.3.0
ARG EKOS_SHA256=c0358a8187cac55ec0c7af4ae3e5e6fd617614f9ba2ba310184a20eacbbc86b9

RUN apt-get update \
 && apt-get install -y --no-install-recommends ca-certificates curl \
 && rm -rf /var/lib/apt/lists/*

RUN set -eux; \
    f="ekos-${EKOS_VERSION}-x86_64-unknown-linux-musl"; \
    curl -fsSL -o /tmp/ekos.tar.gz \
      "https://github.com/alexeyban/EKOS/releases/download/v${EKOS_VERSION}/${f}.tar.gz"; \
    echo "${EKOS_SHA256}  /tmp/ekos.tar.gz" | sha256sum -c -; \
    tar -xzf /tmp/ekos.tar.gz -C /tmp; \
    install -m 0755 "/tmp/${f}/ekos" /usr/local/bin/ekos; \
    rm -rf /tmp/ekos.tar.gz "/tmp/${f}"; \
    ekos --version

WORKDIR /opt/ekos-bird
COPY run.sh ./
COPY cells/ ./cells/

ENTRYPOINT ["/opt/ekos-bird/run.sh"]
