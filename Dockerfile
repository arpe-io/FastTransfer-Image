# syntax=docker/dockerfile:1.7
FROM debian:trixie-slim


# Common runtime packages for self-contained .NET binaries (ICU/SSL/zlib/Kerberos/GSSAPI), CA, tz.
# No curl: it is not used by the image and pulled libcurl + openldap/gnutls/libssh2 (extra CVEs).
# libgssapi-krb5-2 is listed explicitly: it used to come only as a curl dependency, and .NET
# loads it for Kerberos/Negotiate (integrated) authentication.
RUN set -eux; \
    apt-get update; \
    DEBIAN_FRONTEND=noninteractive apt-get upgrade -y; \
    DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
      ca-certificates tzdata \
      passwd \
      libicu76 \
      libssl3 zlib1g libkrb5-3 libgssapi-krb5-2 \
    ; \
    DEBIAN_FRONTEND=noninteractive apt-get purge -y --allow-remove-essential perl-base; \
    apt-get autoremove -y; \
    rm -rf /var/lib/apt/lists/*

# Non-root user
ARG USER=fasttransfer
ARG UID=10001
RUN set -eux; \
    useradd -m -u ${UID} -s /usr/sbin/nologin ${USER}

# Useful directories
WORKDIR /work
RUN mkdir -p /config /data /logs /index \
 && chown -R ${USER}:${USER} /config /data /work /logs /index

# Index of the backups opened by backup sources.
# /index is a volume owned by the non-root user: mount it to keep the indexes between runs.
ENV FASTTRANSFER_INDEX_DIR=/index

# Copy the FastTransfer Linux x64 binary (downloaded by CI at repo root)
COPY --chown=${USER}:${USER} FastTransfer /usr/local/bin/FastTransfer
RUN chmod 0755 /usr/local/bin/FastTransfer

# Pre-warm .NET runtime by running FastTransfer once (triggers decompression)
RUN su - ${USER} -s /bin/sh -c '/usr/local/bin/FastTransfer --version' || true

# OCI Labels
LABEL org.opencontainers.image.title="FastTransfer (CLI) - Runtime Docker Image" \
      org.opencontainers.image.description="Minimal container to run FastTransfer (parallel transfer database to database)" \
      org.opencontainers.image.vendor="Architecture & Performance" \
      org.opencontainers.image.source="https://github.com/aetperf/FastTransfer-Image" \
      org.opencontainers.image.licenses="Proprietary"

VOLUME ["/config", "/data", "/work", "/logs", "/index"]

USER ${USER}
ENTRYPOINT ["/usr/local/bin/FastTransfer"]
