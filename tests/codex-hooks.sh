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
# Codex uses the shell of the user, so check each shell that is installed.
for shell in sh bash zsh; do
	command -v "$shell" >/dev/null 2>&1 || continue
	rm -f "$home/.codex/herdr-agent-state.sh" "$TMP_DIR/ran"

	# On a computer where herdr is not installed the script is absent. The hook must do
	# nothing and succeed, or Codex reports a failed hook at every session start.
	HOME="$home" "$shell" -c "$herdr_command" 2>"$TMP_DIR/stderr" ||
		fail "$shell: the herdr hook must succeed when herdr is not installed"
	[ ! -s "$TMP_DIR/stderr" ] || fail "$shell: the herdr hook must print nothing when herdr is not installed"

	# The script has no execute bit: the hook runs it with bash.
	printf '#!/bin/sh\nprintf "%%s" "$1" >"%s"\n' "$TMP_DIR/ran" >"$home/.codex/herdr-agent-state.sh"
	HOME="$home" "$shell" -c "$herdr_command"
	[ "$(<"$TMP_DIR/ran")" = "session" ] || fail "$shell: the herdr hook must run the script in \$HOME/.codex"

	# A script that fails does not make the hook fail. This is the cost of "|| true".
	printf 'exit 3\n' >"$home/.codex/herdr-agent-state.sh"
	HOME="$home" "$shell" -c "$herdr_command" || fail "$shell: a failed herdr script must not fail the hook"
done
printf '#!/bin/sh\n' >"$home/.codex/herdr-agent-state.sh"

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

# The whole path with real Stow: a plain file becomes a link, and ~/.codex stays real.
if command -v stow >/dev/null 2>&1; then
	stow_home="$TMP_DIR/stow-home"
	mkdir -p "$stow_home/.codex"
	printf '{"hooks": {}}\n' >"$stow_home/.codex/hooks.json"
	printf 'secret\n' >"$stow_home/.codex/auth.json"
	"$backup" "$ROOT_DIR/codex" "$stow_home"
	stow -R -d "$ROOT_DIR" -t "$stow_home" codex
	[ "$stow_home/.codex/hooks.json" -ef "$hooks" ] || fail "hooks.json must link to the package file"
	[ ! -L "$stow_home/.codex" ] || fail "~/.codex must stay a real directory"
	[ -f "$stow_home/.codex/auth.json" ] && [ ! -L "$stow_home/.codex/auth.json" ] ||
		fail "Codex state next to the link must stay"

	# Without ~/.codex, Stow links the whole directory into the repository. This is why
	# install-devcontainer.sh must create it first.
	fold_home="$TMP_DIR/fold-home"
	mkdir -p "$fold_home"
	stow -d "$ROOT_DIR" -t "$fold_home" codex
	[ -L "$fold_home/.codex" ] || fail "This test expects Stow to fold a missing ~/.codex"
	grep -q 'mkdir -p "$HOME/.codex"' "$ROOT_DIR/scripts/install-devcontainer.sh" ||
		fail "install-devcontainer.sh must create ~/.codex before it stows codex"
else
	echo "SKIP: stow is not installed, the link is not checked"
fi

# A missing package directory is not an error.
"$backup" "$TMP_DIR/missing" "$home" || fail "A missing package directory must not fail"

echo "PASS: codex hooks"
