#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT

fail() {
	echo "FAIL: $*" >&2
	exit 1
}

jq -e '
  .mcpServers.backlog.command == "mise" and
  .mcpServers.vaultwire.url == "https://vaultwire.mmorillo.dev/mcp" and
  .mcpServers.vaultwire.oauth.scope == "vault:read vault:write"
' "$ROOT_DIR/pi/.pi/agent/mcp.json" >/dev/null || fail "Pi must keep Backlog and declare Vaultwire"

[[ ! -e "$ROOT_DIR/scripts/setup-vaultwire-claude.sh" ]] || fail "Claude Code uses the claude.ai Vaultwire connector, not a local entry"

echo 'PASS: Pi entry and no local Claude Code entry'
