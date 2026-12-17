#!/usr/bin/env bash
# Stow the packages that only a devcontainer gets: every directory in devcontainer/.
#
# WHY a second stow directory: install-mac.sh stows every top-level package with `stow */`.
# A package that is right only for the sandbox cannot be a top-level one. The directory
# devcontainer/ ignores all its files when it is stowed as a package (.stow-local-ignore),
# so the Mac gets nothing from it. This script uses it as the stow directory instead.
#
# The sandbox can create the target files before this script runs. Stow does not link over
# a plain file, so each one is copied once to <file>.pre-dotfiles and then removed.
# --no-folding keeps the target directories real. A program that writes other files next to
# a linked one then does not write them into this repository.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(dirname "$SCRIPT_DIR")"
STOW_DIR="${1:-$ROOT_DIR/devcontainer}"
TARGET_DIR="${2:-$HOME}"

[ -d "$STOW_DIR" ] || exit 0

for pkg_dir in "$STOW_DIR"/*/; do
	[ -d "$pkg_dir" ] || continue
	pkg="$(basename "$pkg_dir")"
	while IFS= read -r -d '' src; do
		target="$TARGET_DIR/${src#"$pkg_dir"}"
		if [ -e "$target" ] && [ ! -L "$target" ]; then
			[ -e "$target.pre-dotfiles" ] || cp -a "$target" "$target.pre-dotfiles"
			rm -f "$target"
		fi
	done < <(find "$pkg_dir" -type f -print0)
	stow --no-folding -R -d "$STOW_DIR" -t "$TARGET_DIR" "$pkg"
	echo "stow-devcontainer-packages: stowed $pkg"
done
