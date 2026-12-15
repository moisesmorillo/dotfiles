#!/usr/bin/env bash
# Install the Claude Code status line in a devcontainer.
#
# WHY not stow: the sandbox owns ~/.claude/settings.json and copies it on every rebuild,
# so the `claude` package does not stow there. This script runs after that copy. It links
# statusline.sh into ~/.claude and sets only the statusLine key from this repository's
# Claude settings. Every other key stays as the sandbox wrote it.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(dirname "$SCRIPT_DIR")"
SOURCE_DIR="$ROOT_DIR/claude/.claude"
SOURCE_SETTINGS="${1:-$SOURCE_DIR/settings.json}"
CLAUDE_DIR="${2:-${CLAUDE_CONFIG_DIR:-$HOME/.claude}}"
TARGET_SETTINGS="$CLAUDE_DIR/settings.json"
# Write through a symlink to the file it points to, instead of replacing the link.
if [ -L "$TARGET_SETTINGS" ]; then
	TARGET_SETTINGS="$(readlink -f "$TARGET_SETTINGS")"
fi

if ! command -v jq >/dev/null 2>&1; then
	echo "apply-claude-statusline: jq is required" >&2
	exit 1
fi
jq -e '.statusLine | type == "object"' "$SOURCE_SETTINGS" >/dev/null || {
	echo "apply-claude-statusline: no statusLine object in $SOURCE_SETTINGS" >&2
	exit 1
}

mkdir -p "$CLAUDE_DIR"
ln -sfn "$SOURCE_DIR/statusline.sh" "$CLAUDE_DIR/statusline.sh"

if [ -f "$TARGET_SETTINGS" ]; then
	jq -e 'type == "object"' "$TARGET_SETTINGS" >/dev/null || {
		echo "apply-claude-statusline: target settings must be a JSON object: $TARGET_SETTINGS" >&2
		exit 1
	}
else
	printf '{}\n' >"$TARGET_SETTINGS"
fi

TEMP_SETTINGS="$(mktemp "$(dirname "$TARGET_SETTINGS")/.settings.json.XXXXXX")"
trap 'rm -f "$TEMP_SETTINGS"' EXIT
jq --slurpfile source "$SOURCE_SETTINGS" '.statusLine = $source[0].statusLine' \
	"$TARGET_SETTINGS" >"$TEMP_SETTINGS"

if ! cmp -s "$TEMP_SETTINGS" "$TARGET_SETTINGS"; then
	# mktemp creates the file with mode 600. Keep the mode the settings file had.
	chmod "$(stat -c %a "$TARGET_SETTINGS")" "$TEMP_SETTINGS"
	mv "$TEMP_SETTINGS" "$TARGET_SETTINGS"
fi
