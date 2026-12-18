#!/usr/bin/env bash
# The Codex hooks file must work on every computer, and a devcontainer must be able to link it.
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT

fail() {
	echo "FAIL: $*" >&2
	exit 1
}

command -v jq >/dev/null 2>&1 || {
	echo "SKIP: jq is not installed"
	exit 0
}

hooks="$ROOT_DIR/codex/.codex/hooks.json"
backup="$ROOT_DIR/scripts/backup-stow-conflicts.sh"

# No command may name the home directory of one computer.
commands="$(jq -r '.hooks[][].hooks[].command' "$hooks")"
if grep -qE '/Users/|/home/' <<<"$commands"; then
	fail "A hook command must not hold an absolute home path"
fi

# Codex runs a hook command through a shell, so $HOME names the right directory.
herdr_command="$(jq -r '.hooks.SessionStart[].hooks[].command | select(test("herdr-agent-state"))' "$hooks")"
home="$TMP_DIR/home"
mkdir -p "$home/.codex"
printf '#!/bin/sh\nprintf "%%s" "$1" >"%s"\n' "$TMP_DIR/ran" >"$home/.codex/herdr-agent-state.sh"
HOME="$home" sh -c "$herdr_command"
[ "$(<"$TMP_DIR/ran")" = "session" ] || fail "The herdr hook must run the script in \$HOME/.codex"

# A plain file is moved aside once. Other files stay.
printf '{"hooks": {}}\n' >"$home/.codex/hooks.json"
"$backup" "$ROOT_DIR/codex" "$home"
[ ! -e "$home/.codex/hooks.json" ] || fail "A plain hooks.json must be moved aside"
[ "$(<"$home/.codex/hooks.json.pre-dotfiles")" = '{"hooks": {}}' ] || fail "The plain hooks.json must be backed up"
[ -f "$home/.codex/herdr-agent-state.sh" ] || fail "Files that are not in the package must stay"

printf '{"hooks": {"again": []}}\n' >"$home/.codex/hooks.json"
"$backup" "$ROOT_DIR/codex/" "$home"
[ "$(<"$home/.codex/hooks.json.pre-dotfiles")" = '{"hooks": {}}' ] || fail "The first backup must be kept"

# A link is not a plain file: leave it for Stow.
ln -s "$hooks" "$home/.codex/hooks.json"
"$backup" "$ROOT_DIR/codex" "$home"
[ -L "$home/.codex/hooks.json" ] || fail "A link must stay"

# A missing package directory is not an error.
"$backup" "$TMP_DIR/missing" "$home" || fail "A missing package directory must not fail"

echo "PASS: codex hooks"
