#!/usr/bin/env bash
# Move aside the plain files that stop Stow from linking a package.
#
# Stow does not link over a plain file. In a devcontainer the sandbox or a tool can write a
# file before the dotfiles install runs. This script copies each such file once to
# <file>.pre-dotfiles and then removes it. A link stays as it is: a link to this repository
# is already right, and a link to some other place is a conflict that Stow must report.
#
# Usage: backup-stow-conflicts.sh <package directory> [target directory]
set -euo pipefail

PKG_DIR="${1:?usage: backup-stow-conflicts.sh <package directory> [target directory]}"
TARGET_DIR="${2:-$HOME}"
PKG_DIR="${PKG_DIR%/}"

[ -d "$PKG_DIR" ] || exit 0

while IFS= read -r -d '' src; do
	target="$TARGET_DIR/${src#"$PKG_DIR"/}"
	if [ -e "$target" ] && [ ! -L "$target" ]; then
		[ -e "$target.pre-dotfiles" ] || cp -a "$target" "$target.pre-dotfiles"
		rm -f "$target"
	fi
done < <(find "$PKG_DIR" -type f -print0)
