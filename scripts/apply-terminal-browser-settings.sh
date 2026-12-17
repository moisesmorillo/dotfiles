#!/usr/bin/env bash
# Set the Terminal Browser render settings for a devcontainer.
#
# WHY only in a devcontainer: there the browser runs on Linux with no GPU and no native
# scroll helper (the helper is macOS only), and its frames reach the Mac through Rex over
# ssh. With the defaults, scrolling is uneven. On the Mac the defaults are better, so
# install-mac.sh does not call this script.
#
# What the values are (terminal-browser-devcontainer.json), tested by hand on v0.19.0:
#   - render.tiles=on is the one with a clear effect. Scrolling was smooth with it and
#     uneven without it, each time it changed.
#   - render.fps=30 and render.imageRate=400 were set during the same test and not
#     tested alone. They stay because this set of three is the one that worked.
#
# WHY not stow: the sandbox and the CLI both write ~/.config/terminal-browser/settings.json
# (`terminal-browser config set`). This script sets only the keys in the source file. Every
# other key stays as it was.
#
# Linux only: it uses GNU `stat -c`.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SOURCE_SETTINGS="${1:-$SCRIPT_DIR/terminal-browser-devcontainer.json}"
CONFIG_DIR="${2:-${XDG_CONFIG_HOME:-$HOME/.config}/terminal-browser}"
TARGET_SETTINGS="$CONFIG_DIR/settings.json"
# Write through a symlink to the file it points to, instead of replacing the link.
if [ -L "$TARGET_SETTINGS" ]; then
	TARGET_SETTINGS="$(readlink -f "$TARGET_SETTINGS")"
fi

if ! command -v jq >/dev/null 2>&1; then
	echo "apply-terminal-browser-settings: jq is required" >&2
	exit 1
fi
jq -e 'type == "object"' "$SOURCE_SETTINGS" >/dev/null || {
	echo "apply-terminal-browser-settings: source settings must be a JSON object: $SOURCE_SETTINGS" >&2
	exit 1
}

# An empty file is what a failed write can leave behind. Treat it like a missing file.
if [ -s "$TARGET_SETTINGS" ]; then
	jq -e 'type == "object"' "$TARGET_SETTINGS" >/dev/null || {
		echo "apply-terminal-browser-settings: target settings must be a JSON object: $TARGET_SETTINGS" >&2
		exit 1
	}
else
	mkdir -p "$(dirname "$TARGET_SETTINGS")"
	printf '{}\n' >"$TARGET_SETTINGS"
fi

TEMP_SETTINGS="$(mktemp "$(dirname "$TARGET_SETTINGS")/.settings.json.XXXXXX")"
trap 'rm -f "$TEMP_SETTINGS"' EXIT
jq --slurpfile source "$SOURCE_SETTINGS" '. + $source[0]' "$TARGET_SETTINGS" >"$TEMP_SETTINGS"

if ! cmp -s "$TEMP_SETTINGS" "$TARGET_SETTINGS"; then
	# mktemp creates the file with mode 600. Keep the mode the settings file had.
	chmod "$(stat -c %a "$TARGET_SETTINGS")" "$TEMP_SETTINGS"
	mv "$TEMP_SETTINGS" "$TARGET_SETTINGS"
fi
