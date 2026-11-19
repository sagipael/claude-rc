# Claude Code Remote Control container
# Runs `claude remote-control` so the Claude mobile app / claude.ai/code
# can drive a session that uses MCP servers on the local network.
FROM node:22-slim

RUN npm install -g @anthropic-ai/claude-code \
 && npm cache clean --force

# Persist login, trust decisions and session state on a volume
ENV HOME=/data

# Project files (CLAUDE.md, .mcp.json) are baked into the image
COPY workspace/ /workspace/
COPY entrypoint.sh /entrypoint.sh
RUN chmod +x /entrypoint.sh

WORKDIR /workspace
ENTRYPOINT ["/entrypoint.sh"]
