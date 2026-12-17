#!/usr/bin/env bash
# The Codex plugin sync installs what is absent from config.toml and nothing else.
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT

fail() {
	echo "FAIL: $*" >&2
	exit 1
}

cat >"$TMP_DIR/codex" <<'SH'
#!/usr/bin/env bash
printf '%s\n' "$*" >>"${CODEX_FAKE_LOG:?}"
SH
chmod +x "$TMP_DIR/codex"
export CODEX_FAKE_LOG="$TMP_DIR/codex.log" CODEX_BIN="$TMP_DIR/codex" CODEX_HOME="$TMP_DIR/home"
mkdir -p "$CODEX_HOME"

# A computer without a Codex configuration gets the marketplace first, then the plugin.
: >"$CODEX_FAKE_LOG"
"$ROOT_DIR/scripts/sync-codex-plugins.sh" >/dev/null || fail "sync must succeed without config.toml"
printf '%s\n' 'plugin marketplace add moisesmorillo/vaultwire' 'plugin add vaultwire-memory@vaultwire' |
	diff - "$CODEX_FAKE_LOG" || fail "a new computer must add the marketplace and then the plugin"

# Only the absent part is added.
printf '%s\n' '[marketplaces.vaultwire]' >"$CODEX_HOME/config.toml"
: >"$CODEX_FAKE_LOG"
"$ROOT_DIR/scripts/sync-codex-plugins.sh" >/dev/null
grep -Fxq 'plugin add vaultwire-memory@vaultwire' "$CODEX_FAKE_LOG" || fail "the absent plugin must be added"
! grep -Fq 'marketplace add' "$CODEX_FAKE_LOG" || fail "a present marketplace must not be added again"

# A present plugin stays as it is, also when the user turned it off.
printf '%s\n' '[plugins."vaultwire-memory@vaultwire"]' 'enabled = false' >>"$CODEX_HOME/config.toml"
: >"$CODEX_FAKE_LOG"
"$ROOT_DIR/scripts/sync-codex-plugins.sh" >/dev/null
[ ! -s "$CODEX_FAKE_LOG" ] || fail "a second sync must change nothing"

# Claude Code and Pi declare the same plugin in their settings.
jq -e '
  .enabledPlugins["vaultwire-memory@vaultwire"] == true and
  .extraKnownMarketplaces.vaultwire.source == {source: "github", repo: "moisesmorillo/vaultwire"}
' "$ROOT_DIR/claude/.claude/settings.json" >/dev/null || fail "Claude Code must declare the memory plugin"
jq -e '.packages | index("npm:vaultwire-memory") != null' "$ROOT_DIR/pi/.pi/agent/settings.json" >/dev/null ||
	fail "Pi must declare the memory package"

echo "PASS: Codex plugin sync and the memory plugin on the three agents"
