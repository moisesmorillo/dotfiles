#!/usr/bin/env bash
# Install the Codex plugins of this repository that config.toml does not have yet.
# Codex writes machine state to ~/.codex/config.toml, so the repository does not hold that file.
# The check reads the file, because `codex plugin list` can wait without an end.
# Codex updates installed plugins when it starts. Trust the hooks with /hooks after each update.
set -euo pipefail

CODEX_BIN="${CODEX_BIN:-codex}"
CONFIG="${CODEX_HOME:-$HOME/.codex}/config.toml"

# One line for each plugin: <plugin> <marketplace> <marketplace source>
PLUGINS="vaultwire-memory vaultwire moisesmorillo/vaultwire"

if ! command -v "$CODEX_BIN" >/dev/null 2>&1; then
	echo "sync-codex-plugins: codex is not on PATH (run through mise exec or install codex first)" >&2
	exit 1
fi

has_table() {
	[ -f "$CONFIG" ] && grep -Fxq "$1" "$CONFIG"
}

while read -r plugin marketplace source; do
	if ! has_table "[marketplaces.$marketplace]"; then
		"$CODEX_BIN" plugin marketplace add "$source" </dev/null
	fi
	if has_table "[plugins.\"$plugin@$marketplace\"]"; then
		echo "sync-codex-plugins: $plugin already present"
	else
		"$CODEX_BIN" plugin add "$plugin@$marketplace" </dev/null
		echo "sync-codex-plugins: $plugin installed. Open /hooks in Codex and trust its hooks."
	fi
done <<<"$PLUGINS"
