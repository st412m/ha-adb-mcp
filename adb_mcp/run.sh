#!/usr/bin/with-contenv bashio
# shellcheck shell=bash
# App options -> /data/brickproof-adb.json, the adb server shared with the
# androidtv integration, the home subnets for the device search, the token,
# then brickproof-adb: MCP on port 3200.

# The adb keys must survive restarts and updates, or every device asks again
# to allow debugging: HOME=/data puts them in /data/.android.
export HOME=/data
mkdir -p /data/.android

# brickproof-adb reads its settings from a file written on every start; its
# state (token, remembered devices) lives in /data. The token never goes into
# the file. Snapshots stay in /media/adb-mcp, where 1.x kept them, so a
# rollback finds them.
export BRICKPROOF_STATE_DIR=/data
export BRICKPROOF_CONFIG=/data/brickproof-adb.json
export BRICKPROOF_SETTINGS_UI="the app options in Home Assistant"

# The private IPv4 networks of the Home Assistant host, for
# `adb_devices discover=true`: a container sees neither the host's adapters
# nor mDNS. Each at most the /24 around the address.
SUBNETS=""
if ADDRESSES=$(bashio::network 'network.info.ipv4.addresses' '.interfaces[] | select(.enabled and .connected) | .ipv4.address[]?' 2>/dev/null); then
    for addr in ${ADDRESSES}; do
        ip=${addr%/*}
        prefix=${addr#*/}
        [ "${prefix}" = "${addr}" ] && prefix=24
        case "${ip}" in
            172.30.32.*|172.30.33.*) continue ;;   # the Supervisor's own network
            10.*|192.168.*|172.1[6-9].*|172.2[0-9].*|172.3[01].*) ;;
            *) continue ;;
        esac
        if [ "${prefix}" -lt 24 ] 2>/dev/null || [ "${prefix}" -gt 32 ] 2>/dev/null; then
            subnet="${ip%.*}.0/24"
        else
            subnet="${ip}/${prefix}"
        fi
        SUBNETS="${SUBNETS:+${SUBNETS},}${subnet}"
    done
fi
if [ -z "${SUBNETS}" ]; then
    bashio::log.warning "Device search: no home subnet could be read from the Supervisor, so adb_devices discover=true finds nothing; connect devices by their address"
else
    bashio::log.info "Device search checks port 5555 in: ${SUBNETS}"
fi

jq --arg subnets "${SUBNETS}" '{
  log_requests: (.log_requests == true),
  allow_shell: (.allow_shell == true),
  allow_uninstall: (.allow_uninstall == true),
  devices: (.devices // []),
  file_roots: ["/media", "/share"],
  store: "/media/adb-mcp",
  scan_subnets: ($subnets | split(",") | map(select(length > 0)))
}' /data/options.json > "${BRICKPROOF_CONFIG}"

BRICKPROOF_VERSION=$(brickproof-adb --version)
bashio::log.info "ADB MCP Server ${APP_VERSION} (brickproof-adb ${BRICKPROOF_VERSION})"

# The classic adb server, listening on all interfaces (-a), so the androidtv
# integration can share it through the mapped port 5037; brickproof-adb uses
# it on localhost. Readiness is probed on the port, not with an adb client: a
# client run too early would start a second server of its own.
bashio::log.info "Starting adb server (listening on all interfaces)..."
adb -a -P 5037 server nodaemon > /tmp/adb-server.log 2>&1 &
ready=false
for _ in $(seq 1 40); do
    if (exec 3<>/dev/tcp/127.0.0.1/5037) 2>/dev/null; then ready=true; break; fi
    sleep 0.25
done
if [ "${ready}" = true ]; then
    adb devices -l
else
    bashio::log.warning "adb server: not listening on 5037 after 10 s; $(tail -n 3 /tmp/adb-server.log 2>/dev/null | tr '\n' ' ')"
fi

# Token. An empty option means brickproof-adb's own token in /data/token:
# generated when there is none, then written into the option, so it shows on
# the Configuration tab. "changeme", the 1.x default, counts as empty. Any
# other value is used as given; one that breaks the token rules (from 1.x) is
# accepted through BRICKPROOF_ALLOW_LEGACY_TOKEN, and brickproof-adb warns
# about it on every start.
TOKEN=$(bashio::config 'token')
if [ "${TOKEN}" = "null" ]; then TOKEN=""; fi
TOKEN_FILE=/data/token
# Present once the token of /data/token is in the option: an empty option after
# that means the field was cleared for a new token. /data/token without it
# means the write into the option failed: the token is kept and the write is
# tried again.
TOKEN_SAVED=/data/.token-in-option

# Through the Supervisor API (/addons/self/options needs no extra role),
# checked by reading the option back: the return code of bashio::addon.option
# does not carry the API result.
save_token_option() {
    bashio::addon.option 'token' "${1}" > /dev/null || true
    [ "$(bashio::addon.options | jq -r '.token // empty')" = "${1}" ]
}

# "changeme" has its own warning; the "cleared" one would be false then.
CHANGEME=false
if [ "${TOKEN}" = "changeme" ]; then
    bashio::log.warning "token: the option held \"changeme\", the 1.x default; a generated token replaces it, so the connector URL changes: update it in every client"
    TOKEN=""
    CHANGEME=true
fi

if [ -n "${TOKEN}" ]; then
    export BRICKPROOF_TOKEN="${TOKEN}"
    export BRICKPROOF_ALLOW_LEGACY_TOKEN=1
else
    if [ -f "${TOKEN_FILE}" ] && [ ! -f "${TOKEN_SAVED}" ]; then
        bashio::log.info "token: using ${TOKEN_FILE}, not in the token option yet"
    else
        if [ -f "${TOKEN_SAVED}" ] && [ "${CHANGEME}" = false ]; then
            bashio::log.warning "token: the option was cleared: a new token replaces the old one, so the connector URL changes: update it in every client"
        fi
        # Generated by brickproof-adb (32 random bytes, mode 0600). stdout: the
        # connector path, then the Bearer line; shown here once.
        if ! LINES=$(brickproof-adb token --new 2>/tmp/brickproof-token.err); then
            bashio::log.error "token: $(cat /tmp/brickproof-token.err)"
            bashio::exit.nok
        fi
        rm -f "${TOKEN_SAVED}"
        bashio::log.info "token: new token generated and saved to ${TOKEN_FILE}"
        bashio::log.info "claude.ai connector path: ${LINES%%$'\n'*}"
        bashio::log.info "Bearer header: ${LINES#*$'\n'}"
    fi
    if save_token_option "$(cat "${TOKEN_FILE}")"; then
        touch "${TOKEN_SAVED}"
        bashio::log.info "token: saved in the token option (Configuration tab)"
    else
        SLUG=$(hostname | tr '-' '_')
        bashio::log.warning "token: the token option could not be written; the token stays in ${TOKEN_FILE} and is used from there, and the next start tries again. To show it, on the host: docker exec app_${SLUG} brickproof-adb token (container addon_${SLUG} with an older Supervisor)"
    fi
fi

bashio::log.info "Starting brickproof-adb: MCP on port 3200"
exec brickproof-adb serve --host 0.0.0.0 --port 3200
