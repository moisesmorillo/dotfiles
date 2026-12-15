#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT

fail() {
	echo "FAIL: $*" >&2
	exit 1
}

claude_dir="$TMP_DIR/claude"
mkdir -p "$claude_dir"
cat >"$claude_dir/settings.json" <<'JSON'
{
  "model": "opus",
  "statusLine": {"type": "command", "command": "npx -y some-other-statusline"},
  "enabledPlugins": {"example@market": true}
}
JSON
chmod 644 "$claude_dir/settings.json"

"$ROOT_DIR/scripts/apply-claude-statusline.sh" "$TMP_DIR/missing.json" "$claude_dir" 2>/dev/null &&
	fail "A source without statusLine must fail"
[ ! -e "$claude_dir/statusline.sh" ] || fail "A failed run must not link anything"

"$ROOT_DIR/scripts/apply-claude-statusline.sh" "$ROOT_DIR/claude/.claude/settings.json" "$claude_dir"

[ "$(readlink "$claude_dir/statusline.sh")" = "$ROOT_DIR/claude/.claude/statusline.sh" ] ||
	fail "statusline.sh must link to the repository copy"
[ "$(jq -c .statusLine "$claude_dir/settings.json")" = "$(jq -c .statusLine "$ROOT_DIR/claude/.claude/settings.json")" ] ||
	fail "statusLine must come from the repository settings"
[ "$(jq -r .model "$claude_dir/settings.json")" = "opus" ] || fail "Other keys must stay"
[ "$(jq -r '.enabledPlugins["example@market"]' "$claude_dir/settings.json")" = "true" ] ||
	fail "Nested keys must stay"
[ "$(stat -c %a "$claude_dir/settings.json")" = "644" ] || fail "The file mode must stay"

before="$(cat "$claude_dir/settings.json")"
"$ROOT_DIR/scripts/apply-claude-statusline.sh" "$ROOT_DIR/claude/.claude/settings.json" "$claude_dir"
[ "$(cat "$claude_dir/settings.json")" = "$before" ] || fail "A second run must change nothing"

empty_dir="$TMP_DIR/empty"
"$ROOT_DIR/scripts/apply-claude-statusline.sh" "$ROOT_DIR/claude/.claude/settings.json" "$empty_dir"
[ "$(jq -r .statusLine.type "$empty_dir/settings.json")" = "command" ] ||
	fail "A missing settings file must be created with the status line"

bad_dir="$TMP_DIR/bad"
mkdir -p "$bad_dir"
printf 'not json\n' >"$bad_dir/settings.json"
"$ROOT_DIR/scripts/apply-claude-statusline.sh" "$ROOT_DIR/claude/.claude/settings.json" "$bad_dir" 2>/dev/null &&
	fail "A target that is not JSON must fail"
[ "$(cat "$bad_dir/settings.json")" = "not json" ] || fail "A target that is not JSON must stay as it was"

link_dir="$TMP_DIR/link"
mkdir -p "$link_dir"
cp "$TMP_DIR/empty/settings.json" "$TMP_DIR/real-settings.json"
jq 'del(.statusLine)' "$TMP_DIR/real-settings.json" >"$TMP_DIR/real.tmp" && mv "$TMP_DIR/real.tmp" "$TMP_DIR/real-settings.json"
ln -s "$TMP_DIR/real-settings.json" "$link_dir/settings.json"
"$ROOT_DIR/scripts/apply-claude-statusline.sh" "$ROOT_DIR/claude/.claude/settings.json" "$link_dir"
[ -L "$link_dir/settings.json" ] || fail "A settings symlink must stay a symlink"
[ "$(jq -r .statusLine.type "$TMP_DIR/real-settings.json")" = "command" ] ||
	fail "The file behind a settings symlink must get the status line"

echo "PASS: claude statusline"
