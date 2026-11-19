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

cd /workspace

# Server mode: waits for connections from the Claude app / claude.ai/code
exec claude remote-control --name "${RC_NAME:-HA-Home}" "$@"
