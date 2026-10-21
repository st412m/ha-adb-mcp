# Home Assistant app image. The Supervisor builds it from this folder; the
# server, brickproof-adb, comes from npm, pinned below.
FROM ghcr.io/home-assistant/base:3.24-2026.08.0

# The version has one source: config.yaml -> BUILD_VERSION (passed by the
# Supervisor) -> the label below and APP_VERSION, read by run.sh for the
# start banner.
ARG BUILD_VERSION=0.0.0-dev
ENV APP_VERSION=${BUILD_VERSION}

# Toolchain: nodejs (brickproof-adb), android-tools (adb), jq (run.sh). npm
# only for the install, removed after it. Packages float within the Alpine
# branch; `brickproof-adb check --offline` fails the build when adb or the
# screenshot pipeline does not work.
RUN apk add --no-cache nodejs npm android-tools jq \
    && mkdir -p /opt/brickproof-adb \
    && cd /opt/brickproof-adb \
    && npm install --ignore-scripts --omit=optional --no-package-lock --no-save brickproof-adb@1.0.0 \
    && ln -s /opt/brickproof-adb/node_modules/.bin/brickproof-adb /usr/local/bin/brickproof-adb \
    && npm cache clean --force \
    && apk del npm \
    && BRICKPROOF_STATE_DIR=/tmp/brickproof-check brickproof-adb check --offline \
    && rm -rf /tmp/brickproof-check

COPY run.sh /run.sh
RUN chmod a+x /run.sh

LABEL \
  io.hass.version="${BUILD_VERSION}" \
  io.hass.type="addon" \
  io.hass.arch="amd64|aarch64"

CMD [ "/run.sh" ]
