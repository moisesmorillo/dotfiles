#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT

fail() {
	echo "FAIL: $*" >&2
	exit 1
}

for tool in stow jq; do
	command -v "$tool" >/dev/null 2>&1 || {
		echo "SKIP: $tool is not installed"
		exit 0
	}
done

stow_packages="$ROOT_DIR/scripts/stow-devcontainer-packages.sh"
package_settings="$ROOT_DIR/devcontainer/terminal-browser/.config/terminal-browser/settings.json"
rel=".config/terminal-browser/settings.json"

# The package holds the settings that make scrolling smooth in the sandbox.
[ "$(jq -r '."render.tiles"' "$package_settings")" = "on" ] || fail "render.tiles must be on"
[ "$(jq -r '."render.fps"' "$package_settings")" = "30" ] || fail "render.fps must be 30"
[ "$(jq -r '."render.imageRate"' "$package_settings")" = "400" ] || fail "render.imageRate must be 400"
# The debug overlays draw on the page. They must never be part of the package.
if jq -e 'has("render.frameEvents") or has("render.transmitOutlines")' "$package_settings" >/dev/null; then
	fail "The debug overlays must stay out of the package"
fi

# A new home: the file is a link and its directory is a real directory.
home="$TMP_DIR/new"
mkdir -p "$home"
"$stow_packages" "$ROOT_DIR/devcontainer" "$home" >/dev/null
[ "$home/$rel" -ef "$package_settings" ] || fail "settings.json must link to the package file"
[ ! -L "$home/.config/terminal-browser" ] || fail "The settings directory must stay a real directory"
[ ! -L "$home/.config" ] || fail "~/.config must stay a real directory"

"$stow_packages" "$ROOT_DIR/devcontainer" "$home" >/dev/null
[ "$home/$rel" -ef "$package_settings" ] || fail "A second run must keep the link"
[ ! -e "$home/$rel.pre-dotfiles" ] || fail "A link must not be backed up"

# A home where the sandbox already wrote the file: back it up once, then link.
home="$TMP_DIR/existing"
mkdir -p "$home/.config/terminal-browser"
printf '{"render.fps": "display"}\n' >"$home/$rel"
printf '{}\n' >"$home/.config/terminal-browser/shortcuts.json"
"$stow_packages" "$ROOT_DIR/devcontainer" "$home" >/dev/null
[ "$home/$rel" -ef "$package_settings" ] || fail "An existing settings.json must become a link"
[ "$(jq -r '."render.fps"' "$home/$rel.pre-dotfiles")" = "display" ] ||
	fail "The existing settings.json must be backed up"
[ -f "$home/.config/terminal-browser/shortcuts.json" ] || fail "Other files in the directory must stay"

printf '{"render.fps": "60"}\n' >"$TMP_DIR/again.json"
rm "$home/$rel"
cp "$TMP_DIR/again.json" "$home/$rel"
"$stow_packages" "$ROOT_DIR/devcontainer" "$home" >/dev/null
[ "$(jq -r '."render.fps"' "$home/$rel.pre-dotfiles")" = "display" ] ||
	fail "The first backup must be kept"

# The skip list and the explicit list of install-devcontainer.sh apply here too.
home="$TMP_DIR/skipped"
mkdir -p "$home"
DOTFILES_SKIP_PACKAGES="zsh terminal-browser" "$stow_packages" "$ROOT_DIR/devcontainer" "$home" >/dev/null
[ ! -e "$home/$rel" ] || fail "A package in DOTFILES_SKIP_PACKAGES must not be stowed"
DOTFILES_PACKAGES="zsh nvim" "$stow_packages" "$ROOT_DIR/devcontainer" "$home" >/dev/null
[ ! -e "$home/$rel" ] || fail "A package that is not in DOTFILES_PACKAGES must not be stowed"
DOTFILES_PACKAGES="zsh terminal-browser" "$stow_packages" "$ROOT_DIR/devcontainer" "$home" >/dev/null
[ "$home/$rel" -ef "$package_settings" ] || fail "A package in DOTFILES_PACKAGES must be stowed"

# A link to some other file is a conflict: fail and leave the link as it was.
home="$TMP_DIR/foreign"
mkdir -p "$home/.config/terminal-browser"
ln -s "$TMP_DIR/again.json" "$home/$rel"
if "$stow_packages" "$ROOT_DIR/devcontainer" "$home" >/dev/null 2>&1; then
	fail "A link to another file must be reported as a conflict"
fi
[ "$(readlink "$home/$rel")" = "$TMP_DIR/again.json" ] || fail "A link to another file must stay"

# A missing stow directory is not an error.
"$stow_packages" "$TMP_DIR/missing" "$TMP_DIR/new" || fail "A missing stow directory must not fail"

# The Mac stows every top-level directory. It must get nothing from devcontainer/.
home="$TMP_DIR/mac"
mkdir -p "$home"
stow -d "$ROOT_DIR" -t "$home" devcontainer
[ -z "$(ls -A "$home")" ] || fail "Stowing devcontainer/ as a package must link nothing"

grep -q 'stow-devcontainer-packages.sh' "$ROOT_DIR/scripts/install-devcontainer.sh" ||
	fail "install-devcontainer.sh must stow the devcontainer packages"
if grep -q 'stow-devcontainer-packages.sh' "$ROOT_DIR/scripts/install-mac.sh"; then
	fail "install-mac.sh must not stow the devcontainer packages"
fi

echo "PASS: devcontainer packages"
