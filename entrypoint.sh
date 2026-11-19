#!/bin/sh
set -e

# Fail fast if required configuration is missing
if [ -z "$HA_MCP_URL" ]; then
  echo "ERROR: HA_MCP_URL is not set (see .env.example)" >&2
  exit 1
fi

# Pre-approve the project's .mcp.json servers in the user settings
# and pre-trust /workspace.
# (Project-level settings cannot self-approve MCP servers.)
node - <<'JS'
const fs = require('fs');
const dir = `${process.env.HOME}/.claude`;
const file = `${dir}/settings.json`;
fs.mkdirSync(dir, { recursive: true });
let s = {};
try { s = JSON.parse(fs.readFileSync(file, 'utf8')); } catch {}
const servers = new Set(s.enabledMcpjsonServers || []);
servers.add('home-assistant');
s.enabledMcpjsonServers = [...servers];
fs.writeFileSync(file, JSON.stringify(s, null, 2) + '\n');

// Mark /workspace as trusted (it only contains our own baked-in files),
// so the server can start without the interactive trust dialog.
const cfgFile = `${process.env.HOME}/.claude.json`;
let cfg = {};
try { cfg = JSON.parse(fs.readFileSync(cfgFile, 'utf8')); } catch {}
cfg.projects = cfg.projects || {};
cfg.projects['/workspace'] = { ...(cfg.projects['/workspace'] || {}), hasTrustDialogAccepted: true };
fs.writeFileSync(cfgFile, JSON.stringify(cfg, null, 2) + '\n', { mode: 0o600 });
JS

# If the MCP hostname (taken from HA_MCP_URL) can't be resolved inside the
# container, map it to the Docker host (host.docker.internal, see compose).
MCP_HOST=$(node -e 'console.log(new URL(process.env.HA_MCP_URL).hostname)')
if ! getent hosts "$MCP_HOST" >/dev/null 2>&1; then
  HOST_IP=$(getent hosts host.docker.internal | awk '{print $1; exit}')
  if [ -n "$HOST_IP" ]; then
    echo "$HOST_IP $MCP_HOST" >> /etc/hosts
    echo "Mapped $MCP_HOST -> $HOST_IP (Docker host)"
  else
    echo "WARNING: cannot resolve $MCP_HOST and host.docker.internal is not set" >&2
  fi
fi

cd /workspace

# Server mode: waits for connections from the Claude app / claude.ai/code
exec claude remote-control --name "${RC_NAME:-HA-Home}" "$@"
