# claude-rc

Run [Claude Code Remote Control](https://code.claude.com/docs/en/remote-control) in a Docker container,
so the Claude mobile app (or claude.ai/code) can drive a session that uses MCP servers
on your **local network** - e.g. a Home Assistant MCP - without exposing anything to the internet.

## How it works

- The container runs `claude remote-control` (server mode).
- It makes **outbound HTTPS only** to the Anthropic API - no inbound ports, no port forwarding.
- The phone app is just a window into the session; tools and MCP calls execute inside the container,
  inside your LAN.

## Requirements

- Docker + Docker Compose
- A claude.ai **Pro / Max / Team / Enterprise** subscription (API keys are not supported)
- An HTTP MCP endpoint reachable from the Docker host (e.g. `ha-mcp` on `http://homeassistant.local:9584/private_...`)

## Files

| File | Purpose |
|------|---------|
| `Dockerfile` | Node image with Claude Code installed; `HOME=/data` |
| `entrypoint.sh` | Validates env, pre-approves the MCP server, pre-trusts `/workspace`, maps the MCP hostname if needed, starts the server |
| `docker-compose.example.yaml` | Example service definition - copy to `docker-compose.yaml` (not committed) |
| `.github/workflows/main.yml` | Builds the image and pushes it to `ghcr.io` on every push to `main` |
| `workspace/.mcp.json` | MCP server definition, URL taken from `${HA_MCP_URL}` |
| `workspace/CLAUDE.md` | Rules for every session (which MCP to use, language, etc.) |
| `.env.example` | Template for `.env` (secrets - never committed) |
| `data/` | Login credentials and session state (volume - never committed) |

## Setup

### 1. Clone and configure

```bash
git clone git@github.com:<your-user>/claude-rc.git /opt/docker/claude
cd /opt/docker/claude
cp docker-compose.example.yaml docker-compose.yaml
cp .env.example .env
chmod 600 .env
# edit .env: set HA_MCP_URL
# edit docker-compose.yaml if needed (e.g. RC_NAME, or switch to a local build)
```

`.env` holds only `HA_MCP_URL`. Everything else (image, session name) lives in
`docker-compose.yaml`.

**MCP hostname resolution:** the entrypoint takes the hostname from `HA_MCP_URL`.
If it can't be resolved inside the container (e.g. a local name like `myhost.lan` that
only the host knows), it is mapped to the Docker host via `host.docker.internal`.
If the MCP server runs on another machine, use a resolvable name or an IP in
`HA_MCP_URL`.

### 2. Get the image and log in (one time)

Pull the prebuilt image from GitHub Container Registry:

```bash
docker compose pull
```

Or build it locally: uncomment `build: .` in `docker-compose.yaml`, then:

```bash
docker compose build
```

Then sign in:

```bash
docker compose run --rm --entrypoint claude claude-rc auth login
```

Open the printed URL, sign in with your claude.ai account and paste the code back.
Credentials are stored in `./data`.

> Do not use `claude setup-token` / `CLAUDE_CODE_OAUTH_TOKEN` - those tokens cannot
> establish Remote Control sessions.

### 3. Verify the MCP connection

```bash
docker compose run --rm -T --entrypoint sh claude-rc \
  -c "sed '/^exec claude/d' /entrypoint.sh | sh && claude mcp list"
```

Expected: `home-assistant: ${HA_MCP_URL} (HTTP) - ✔ Connected`

### 4. Start and accept the one-time prompt

```bash
docker compose up -d
docker attach claude-rc
```

Answer `y` to **Enable Remote Control?**, then detach with **Ctrl-P, Ctrl-Q**
(not Ctrl-C - that stops the server). The answer is saved in `./data`, so restarts
need no interaction.

### 5. Connect from your phone

Open the Claude app -> **Code** -> pick the session named after `RC_NAME` (default `HA-Home`)
(computer icon, green dot). Make sure the app is signed in to the **same account
and organization** as the container.

## Operations

```bash
docker logs -f claude-rc                      # status / activity
docker compose restart                        # restart server (sessions resume)
docker compose pull && docker compose up -d   # update to the latest prebuilt image
docker compose up -d --build                  # local build: apply changes to workspace/ or Dockerfile
docker compose build --no-cache               # local build: update Claude Code to the latest version
```

## Security notes

- Anyone signed in to your Claude account can control what the MCP can do.
  Consider enabling **Require trusted devices** in your claude.ai account settings.
- `HA_MCP_URL` contains a secret path - keep it only in `.env`.
- Session transcripts are stored by Anthropic (as with any Claude Code session);
  execution stays local.
