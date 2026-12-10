#!/usr/bin/env bash
# Set up Rex on this Mac: appearance (theme, font, tabs) and SSH access.
#
# Appearance: Rex keeps its theme, font and tab layout in the macOS preferences domain
# com.superlogical.rex, not in ~/.config/rex/init.lua (stow links only init.lua and themes).
# Rex writes its old values back when it quits, so this part runs only while Rex is closed.
#
# SSH: a Rex client (the iPhone app, or `rex -S ssh://user@host`) logs in with SSH and runs
# `rex` on this machine. An SSH login does not load .zshrc, so it does not find the
# rex binary inside the app bundle. Rex also looks in ~/.local/bin, so link it there.
# The link points to Versions/Current and stays valid after Rex updates.
#
# Safe to run again. Quit Rex (cmd+q), then run it from another terminal (Terminal.app):
#   bash scripts/setup-rex.sh
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
REX_THEMES="$ROOT_DIR/rex/.config/rex/themes/custom-themes.json"
REX_BIN="$HOME/Library/Application Support/com.superlogical.rex/RexServer/Versions/Current/Rex Server.app/Contents/MacOS/rex"
LINK="$HOME/.local/bin/rex"

################################################################################
# Appearance
################################################################################
apply_appearance() {
	local domain="com.superlogical.rex"
	if [ -f "$REX_THEMES" ]; then
		# Rex stores its custom themes as a JSON array in a data value.
		defaults write "$domain" Workspace.customThemes -data "$(xxd -p "$REX_THEMES" | tr -d '\n')"
		defaults write "$domain" Workspace.darkThemeID -string "custom-8AABDBA9-F09D-4F43-97BB-968B906E5372"
	fi
	defaults write "$domain" Workspace.appearance -string "dark"
	defaults write "$domain" Workspace.lightThemeID -string "merino-light"
	defaults write "$domain" Workspace.interfaceStyle -string "useTheme"
	defaults write "$domain" Workspace.usesPaneGlass -bool true
	defaults write "$domain" Workspace.terminalFontName -string "JetBrainsMono Nerd Font Mono"
	defaults write "$domain" Workspace.terminalFontPointSize -string "17.5"
	defaults write "$domain" Workspace.paneDensity -string "comfortable"
	defaults write "$domain" Workspace.showsPaneHeaders -bool true
	defaults write "$domain" Workspace.inactivePaneFadeMode -string "both"
	defaults write "$domain" Workspace.tabIconTintMode -string "off"
	# Vertical tabs in a sidebar on the left.
	defaults write "$domain" Workspace.tabStyle -string "vertical"
	defaults write "$domain" Workspace.sidebarPosition -string "left"
	defaults write "$domain" Workspace.sidebarTextPointSize -float 15
	defaults write "$domain" rex.agents.names-sessions -bool true
}

# The app process is "Rex". The server process is "rex" and does not overwrite preferences.
if pgrep -xq Rex; then
	echo "setup-rex: Rex is open. Appearance NOT applied."
	echo "setup-rex: Quit Rex (cmd+q), then run this again from Terminal.app."
else
	apply_appearance
	echo "setup-rex: appearance applied (Rose Pine, JetBrainsMono Nerd Font, vertical tabs)."
fi

################################################################################
# SSH access
################################################################################
if [ ! -x "$REX_BIN" ]; then
	echo "setup-rex: Rex is not installed (no $REX_BIN). Install Rex, open it once, then run this again."
	exit 0
fi

mkdir -p "$(dirname "$LINK")"
ln -sfn "$REX_BIN" "$LINK"
echo "setup-rex: $LINK -> $REX_BIN"

# SSH access also needs Remote Login (System Settings > General > Sharing).
if nc -z -G 2 127.0.0.1 22 >/dev/null 2>&1; then
	echo "setup-rex: Remote Login is on."
else
	echo "setup-rex: Remote Login is off. Turn it on in System Settings > General > Sharing."
fi
