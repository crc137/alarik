# One container for Alarik API + Console + nginx reverse proxy.
# Builds on top of the official images — no Swift/Node sources are compiled here.

# Pin both Alarik images to the same tag as the repository's VERSION file.
# Override with ALARIK_VERSION in .env to follow a newer release.
ARG ALARIK_VERSION=1.0.0-beta-17

FROM ghcr.io/achtungsoftware/alarik:${ALARIK_VERSION} AS backend
FROM ghcr.io/achtungsoftware/alarik-console:${ALARIK_VERSION} AS frontend

# Same Node major the official console image is built with. The glibc build is
# required because the backend image is Ubuntu-based (console image is Alpine).
FROM node:22.23.2-bookworm-slim AS node

FROM backend

USER root

# nginx binds the public port and forwards to the API/console on loopback.
RUN apt-get update \
    && apt-get install -y --no-install-recommends nginx \
    && rm -rf /var/lib/apt/lists/*

COPY --from=node /usr/local/bin/node /usr/local/bin/node

# NUXT_PUBLIC_* are read by Nitro at runtime, so keep the console server alive:
# shipping only its static files would bake in the default URLs.
COPY --from=frontend --chown=999:999 /app/.output /app/console/.output

COPY nginx.conf /etc/nginx/nginx.conf
COPY entrypoint.sh /usr/local/bin/entrypoint.sh

RUN chmod 755 /usr/local/bin/entrypoint.sh \
    && mkdir -p /app/Storage \
    && chown -R 999:999 /app/Storage /app/console \
    && chmod 755 /app

EXPOSE 3000

# Keep the same uid as the official backend image so an existing
# alarik-storage volume stays writable after migration.
USER 999:999

ENTRYPOINT ["/usr/local/bin/entrypoint.sh"]
CMD []
