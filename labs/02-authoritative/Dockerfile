FROM debian:trixie-slim
RUN apt-get update && apt-get install -y --no-install-recommends bind9 bind9-utils nsd \
    && rm -rf /var/lib/apt/lists/*
WORKDIR /tmp
