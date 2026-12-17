#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT

fail() {
	echo "FAIL: $*" >&2
	exit 1
}

apply="$ROOT_DIR/scripts/apply-terminal-browser-settings.sh"
source_settings="$ROOT_DIR/scripts/terminal-browser-devcontainer.json"

config_dir="$TMP_DIR/config"
mkdir -p "$config_dir"
printf '{\n  "telemetry.usage": "off",\n  "render.fps": "display"\n}\n' >"$config_dir/settings.json"
chmod 644 "$config_dir/settings.json"

"$apply" "$TMP_DIR/missing.json" "$config_dir" 2>/dev/null &&
	fail "A missing source must fail"
[ "$(jq -r '."render.fps"' "$config_dir/settings.json")" = "display" ] ||
	fail "A failed run must change nothing"

"$apply" "$source_settings" "$config_dir"
[ "$(jq -r '."render.fps"' "$config_dir/settings.json")" = "30" ] ||
	fail "render.fps must come from the repository settings"
[ "$(jq -r '."render.imageRate"' "$config_dir/settings.json")" = "400" ] ||
	fail "render.imageRate must come from the repository settings"
[ "$(jq -r '."render.tiles"' "$config_dir/settings.json")" = "on" ] ||
	fail "render.tiles must come from the repository settings"
[ "$(jq -r '."telemetry.usage"' "$config_dir/settings.json")" = "off" ] || fail "Other keys must stay"
[ "$(stat -c %a "$config_dir/settings.json")" = "644" ] || fail "The file mode must stay"

before="$(<"$config_dir/settings.json")"
"$apply" "$source_settings" "$config_dir"
[ "$(<"$config_dir/settings.json")" = "$before" ] || fail "A second run must change nothing"

empty_dir="$TMP_DIR/empty/terminal-browser"
"$apply" "$source_settings" "$empty_dir"
[ "$(jq -r '."render.tiles"' "$empty_dir/settings.json")" = "on" ] ||
	fail "A missing settings file must be created with the render settings"

bad_dir="$TMP_DIR/bad"
mkdir -p "$bad_dir"
printf 'not json\n' >"$bad_dir/settings.json"
"$apply" "$source_settings" "$bad_dir" 2>/dev/null && fail "A target that is not JSON must fail"
[ "$(<"$bad_dir/settings.json")" = "not json" ] || fail "A target that is not JSON must stay as it was"

link_dir="$TMP_DIR/link"
mkdir -p "$link_dir"
printf '{"updates.check": "off"}\n' >"$TMP_DIR/real-settings.json"
ln -s "$TMP_DIR/real-settings.json" "$link_dir/settings.json"
"$apply" "$source_settings" "$link_dir"
[ -L "$link_dir/settings.json" ] || fail "A settings symlink must stay a symlink"
[ "$(jq -r '."render.tiles"' "$TMP_DIR/real-settings.json")" = "on" ] ||
	fail "The file behind a settings symlink must get the render settings"
[ "$(jq -r '."updates.check"' "$TMP_DIR/real-settings.json")" = "off" ] ||
	fail "The file behind a settings symlink must keep its other keys"

zero_dir="$TMP_DIR/zero"
mkdir -p "$zero_dir"
: >"$zero_dir/settings.json"
"$apply" "$source_settings" "$zero_dir"
[ "$(jq -r '."render.tiles"' "$zero_dir/settings.json")" = "on" ] ||
	fail "An empty settings file must get the render settings"

dangling_dir="$TMP_DIR/dangling"
mkdir -p "$dangling_dir"
ln -s "$TMP_DIR/not-there-yet.json" "$dangling_dir/settings.json"
"$apply" "$source_settings" "$dangling_dir"
[ -L "$dangling_dir/settings.json" ] || fail "A dangling settings symlink must stay a symlink"
[ "$(jq -r '."render.tiles"' "$TMP_DIR/not-there-yet.json")" = "on" ] ||
	fail "The file a dangling settings symlink points to must be created with the render settings"

# The debug overlays draw on the page. They must never be part of the set.
jq -e 'has("render.frameEvents") or has("render.transmitOutlines")' "$source_settings" >/dev/null &&
	fail "The debug overlays must stay out of the repository settings"

grep -q 'apply-terminal-browser-settings.sh' "$ROOT_DIR/scripts/install-devcontainer.sh" ||
	fail "install-devcontainer.sh must apply the settings"
if grep -q 'apply-terminal-browser-settings.sh' "$ROOT_DIR/scripts/install-mac.sh"; then
	fail "install-mac.sh must keep the Terminal Browser defaults"
fi

echo "PASS: terminal browser settings"
