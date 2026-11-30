#!/bin/sh
set -eu
umask 077

extension_id=burbot-monitoring-agent@burbot.local
profile=/var/lib/burbot/profile
managed_dir=/var/lib/burbot/.mozilla/managed-storage
install -d -m 0700 "$profile/extensions" "$managed_dir"

if [ -n "${BURBOT_MONITORING_AGENT_TOKEN_FILE:-}" ]; then
  if [ -n "${BURBOT_MONITORING_AGENT_TOKEN:-}" ]; then
    echo "Set either the Browser Agent token or its file path." >&2
    exit 1
  fi
  BURBOT_MONITORING_AGENT_TOKEN=$(cat -- "$BURBOT_MONITORING_AGENT_TOKEN_FILE")
  export BURBOT_MONITORING_AGENT_TOKEN
fi

config=$(mktemp "$managed_dir/config.XXXXXX")
jq -en --arg id "$extension_id" '
  env as $env |
  ($env.BURBOT_MONITORING_ENABLED // "true") as $enabled |
  ($env.BURBOT_MONITORING_AGENT_MODE // "strict") as $mode |
  ($env.BURBOT_MONITORING_ALLOWED_ORIGINS // "" | split(",") |
    map(gsub("^\\s+|\\s+$"; "") | select(length > 0))) as $origins |
  if $enabled != "true" and $enabled != "false" then
    error("BURBOT_MONITORING_ENABLED must be true or false")
  elif $mode != "strict" and $mode != "trusted" then
    error("BURBOT_MONITORING_AGENT_MODE must be strict or trusted")
  elif $enabled == "true" and
    ([$env.BURBOT_API_ORIGIN, $env.BURBOT_STORAGE_ORIGIN, $env.BURBOT_MONITORING_AGENT_TOKEN] |
      any(. == null or . == "")) then
    error("Set the API origin, storage origin, and issued Browser Agent token")
  elif $enabled == "true" and $mode == "strict" and ($origins | length) == 0 then
    error("Set BURBOT_MONITORING_ALLOWED_ORIGINS for strict monitoring")
  else
    {
      name: $id,
      description: "Burbot monitoring configuration",
      type: "storage",
      data: {burbotMonitoringSettings: {
        enabled: ($enabled == "true"),
        mode: $mode,
        apiOrigin: ($env.BURBOT_API_ORIGIN // ""),
        storageOrigin: ($env.BURBOT_STORAGE_ORIGIN // ""),
        agentToken: ($env.BURBOT_MONITORING_AGENT_TOKEN // ""),
        allowedOrigins: $origins
      }}
    }
  end
' > "$config"
mv -f "$config" "$managed_dir/$extension_id.json"
unset BURBOT_MONITORING_AGENT_TOKEN

certificate_name="Burbot monitoring private CA"
if [ -f "$profile/cert9.db" ] &&
   certutil -L -d "sql:$profile" -n "$certificate_name" >/dev/null 2>&1; then
  certutil -D -d "sql:$profile" -n "$certificate_name"
fi
if [ -n "${BURBOT_TLS_CA_FILE:-}" ]; then
  if [ ! -f "$profile/cert9.db" ]; then
    certutil -N --empty-password -d "sql:$profile"
  fi
  certutil -A -d "sql:$profile" -n "$certificate_name" -t "C,," -a \
    -i "$BURBOT_TLS_CA_FILE"
fi

xpi="$profile/extensions/$extension_id.xpi"
if ! cmp -s /opt/burbot/monitoring-agent.xpi "$xpi"; then
  install -m 0600 /opt/burbot/monitoring-agent.xpi "$xpi"
fi
install -m 0600 /opt/burbot/user.js "$profile/user.js"
echo "Starting the Burbot Monitoring Agent in Firefox headless."
exec /opt/firefox/firefox -headless -no-remote -profile "$profile" about:blank
