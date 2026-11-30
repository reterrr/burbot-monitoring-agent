# syntax=docker/dockerfile:1
FROM node:24-bookworm-slim@sha256:873f586f3794f52281bd039bf02c048a0be08fde619338f9941bad1eb6b34530 AS build
WORKDIR /build
RUN --mount=type=bind,target=/src \
    --mount=type=cache,target=/root/.npm \
    --mount=type=secret,id=build_ca \
    if [ -f /run/secrets/build_ca ]; then export NODE_EXTRA_CA_CERTS=/run/secrets/build_ca; fi \
    && cp -r /src/package*.json /src/src /src/headless /src/public /src/scripts . \
    && npm ci --no-audit --no-fund \
    && npm run build \
    && rm -rf node_modules

FROM debian:bookworm-slim@sha256:e67eeead736ff7bbe258ef088bff683635c561b1fcfefad0806c1df4ab49ce0e
ARG TARGETARCH
# Mozilla's en-US Linux x86_64 Developer Edition build.
RUN --mount=from=build,source=/build/dist,target=/bundles \
    --mount=type=bind,source=docker,target=/runtime \
    --mount=type=secret,id=build_ca \
    if [ -f /run/secrets/build_ca ]; then export CURL_CA_BUNDLE=/run/secrets/build_ca; fi \
    && test "$TARGETARCH" = amd64 \
    && apt-get update \
    && apt-get install -y --no-install-recommends \
       ca-certificates curl fonts-liberation jq libasound2 libdbus-glib-1-2 \
       libgtk-3-0 libnss3-tools libpci3 libx11-xcb1 libxtst6 xz-utils \
    && rm -rf /var/lib/apt/lists/* \
    && curl -fsSL --retry 3 --max-time 180 \
       https://archive.mozilla.org/pub/devedition/releases/162.0b3/linux-x86_64/en-US/firefox-162.0b3.tar.xz \
       -o /tmp/firefox.tar.xz \
    && echo "7a683269ba26c9a4c692c720121cae2b51faa7e55f61f3bde254d8dfb86b9c72  /tmp/firefox.tar.xz" | sha256sum -c - \
    && tar -xJf /tmp/firefox.tar.xz -C /opt \
    && rm /tmp/firefox.tar.xz \
    && groupadd --gid 10001 burbot \
    && useradd --uid 10001 --gid 10001 --home-dir /var/lib/burbot \
       --create-home --no-log-init burbot \
    && install -d -m 0700 -o burbot -g burbot /var/lib/burbot/profile \
    && install -d /opt/burbot \
    && install -m 0644 /bundles/monitoring-agent.xpi /runtime/user.js /opt/burbot/ \
    && install -m 0644 /runtime/policies.json /opt/firefox/distribution/policies.json \
    && install -m 0755 /runtime/entrypoint.sh /opt/burbot/entrypoint.sh
USER 10001:10001
ENTRYPOINT ["/opt/burbot/entrypoint.sh"]
