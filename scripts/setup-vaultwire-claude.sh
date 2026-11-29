#!/usr/bin/env bash
set -euo pipefail

if [[ -n "${CLAUDE_CONFIG_DIR:-}" ]]; then
	echo 'setup-vaultwire-claude: CLAUDE_CONFIG_DIR is not supported. Unset it to use the standard user config.' >&2
	exit 1
fi

CONFIG="$HOME/.claude.json"
URL='https://vaultwire.mmorillo.dev/mcp'

if [[ -f "$CONFIG" ]]; then
	if ! jq -e 'type == "object" and ((.mcpServers // {}) | type == "object")' "$CONFIG" >/dev/null 2>&1; then
		echo 'setup-vaultwire-claude: ~/.claude.json is not a valid Claude config with a user server map.' >&2
		exit 1
	fi
	if jq -e '(.mcpServers // {}) | has("vaultwire")' "$CONFIG" >/dev/null; then
		echo 'setup-vaultwire-claude: Vaultwire already exists in the user server map. Keeping it.'
		exit 0
	fi
fi

claude mcp add --transport http --scope user vaultwire "$URL"
