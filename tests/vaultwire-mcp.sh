#!/usr/bin/env bash
set -euo pipefail
unset CLAUDE_CONFIG_DIR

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

home="$TMP_DIR/home"
bin="$TMP_DIR/bin"
mkdir -p "$home" "$bin"
cat >"$bin/claude" <<'MOCK'
#!/usr/bin/env bash
set -euo pipefail
printf '%s\n' "$*" >>"$CALL_LOG"
if [[ "${CLAUDE_FAIL:-0}" == 1 ]]; then
	exit 23
fi
if [[ "$*" == 'mcp add --transport http --scope user vaultwire https://vaultwire.mmorillo.dev/mcp' ]]; then
	config="$HOME/.claude.json"
	tmp="$config.tmp"
	if [[ -f "$config" ]]; then
		jq '.mcpServers = (.mcpServers // {}) + {vaultwire: {url: "https://vaultwire.mmorillo.dev/mcp"}}' \
			"$config" >"$tmp"
	else
		printf '{"mcpServers":{"vaultwire":{"url":"https://vaultwire.mmorillo.dev/mcp"}}}\n' >"$tmp"
	fi
	mv "$tmp" "$config"
fi
MOCK
chmod +x "$bin/claude"

profile_dir="$TMP_DIR/alternate-profile"
mkdir -p "$profile_dir"
printf '{"mcpServers":{"vaultwire":{"token":"do-not-read"}}}\n' >"$profile_dir/config.json"
if HOME="$home" PATH="$bin:$PATH" CALL_LOG="$TMP_DIR/calls" CLAUDE_CONFIG_DIR="$profile_dir" \
	bash "$ROOT_DIR/scripts/setup-vaultwire-claude.sh" >"$TMP_DIR/alternate.out" 2>&1; then
	fail "Nonempty CLAUDE_CONFIG_DIR must fail"
fi
grep -Fq 'CLAUDE_CONFIG_DIR is not supported' "$TMP_DIR/alternate.out" ||
	fail "Reject alternate Claude config paths before reading a profile"
if grep -Fq 'do-not-read' "$TMP_DIR/alternate.out"; then
	fail "Do not print alternate profile data"
fi
[[ ! -s "$TMP_DIR/calls" ]] || fail "Do not call Claude with an alternate config directory"

run_setup() {
	HOME="$home" PATH="$bin:$PATH" CALL_LOG="$TMP_DIR/calls" bash "$ROOT_DIR/scripts/setup-vaultwire-claude.sh"
}

run_setup || fail "Setup must add Vaultwire for a new user"
[[ "$(cat "$TMP_DIR/calls")" == 'mcp add --transport http --scope user vaultwire https://vaultwire.mmorillo.dev/mcp' ]] ||
	fail "Setup must add the user-scoped HTTP server"

: >"$TMP_DIR/calls"
run_setup || fail "Repeat setup must succeed"
[[ ! -s "$TMP_DIR/calls" ]] || fail "Repeat setup must keep the existing entry"

cat >"$home/.claude.json" <<'JSON'
{"mcpServers":{"vaultwire":{"url":"https://other.example/mcp"},"private-profile":{"token":"do-not-print"}}}
JSON
: >"$TMP_DIR/calls"
run_setup >"$TMP_DIR/existing.out" || fail "Existing user entry must succeed"
[[ ! -s "$TMP_DIR/calls" ]] || fail "Existing entry must not be replaced"
if grep -Fq 'do-not-print' "$TMP_DIR/existing.out"; then
	fail "Setup must not print profile data"
fi

printf '{invalid json\n' >"$home/.claude.json"
if run_setup >"$TMP_DIR/invalid.out" 2>&1; then
	fail "Invalid Claude config must fail"
fi
if grep -Fq 'do-not-print' "$TMP_DIR/invalid.out"; then
	fail "Setup must not print profile data"
fi

rm "$home/.claude.json"
: >"$TMP_DIR/calls"
if HOME="$home" PATH="$bin:$PATH" CALL_LOG="$TMP_DIR/calls" CLAUDE_FAIL=1 \
	bash "$ROOT_DIR/scripts/setup-vaultwire-claude.sh" >/dev/null 2>&1; then
	fail "CLI failure must fail setup"
fi
[[ "$(cat "$TMP_DIR/calls")" == 'mcp add --transport http --scope user vaultwire https://vaultwire.mmorillo.dev/mcp' ]] ||
	fail "CLI failure must follow the expected add command"

echo 'PASS: Pi entry, new user, repeat setup, existing entry, invalid JSON, and CLI failure'
