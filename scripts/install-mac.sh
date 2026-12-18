#!/bin/bash

# Get the directory where the script is located
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(dirname "$SCRIPT_DIR")"

### Select environment ###
echo ""
echo "Select your dotfiles environment:"
echo "  1) personal — base + personal apps (default)"
echo "  2) work     — base + work apps"
echo "  3) all      — base + personal + work apps"
echo ""
read -rp "Enter choice [1]: " env_choice
case "$env_choice" in
2) DOTFILES_ENV="work" ;;
3) DOTFILES_ENV="all" ;;
*) DOTFILES_ENV="personal" ;;
esac
echo "Environment set to: $DOTFILES_ENV"
echo ""

### Uninstall Brew ###
/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/uninstall.sh)"

### Install Brew ###
/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
eval "$(/opt/homebrew/bin/brew shellenv)"

if ! command -v brew &>/dev/null; then
	echo "brew could not be found, exiting"
	exit 1
fi

### Install mise ###
curl https://mise.run | sh
eval "$(~/.local/bin/mise activate bash)"

### Update Brew ###
brew update && brew upgrade

### Install from Brewfiles (layered by environment)
echo "Installing Brewfile.base..."
if ! brew bundle install --file=./brew/Brewfile.base; then
	echo "brew bundle (base) failed, exiting"
	exit 1
fi

if [[ "$DOTFILES_ENV" == "personal" || "$DOTFILES_ENV" == "all" ]]; then
	echo "Installing Brewfile.personal..."
	if ! brew bundle install --file=./brew/Brewfile.personal; then
		echo "brew bundle (personal) failed, exiting"
		exit 1
	fi
fi

if [[ "$DOTFILES_ENV" == "work" || "$DOTFILES_ENV" == "all" ]]; then
	echo "Installing Brewfile.work..."
	if ! brew bundle install --file=./brew/Brewfile.work; then
		echo "brew bundle (work) failed, exiting"
		exit 1
	fi
fi

### Update docker config file
. ./scripts/update-docker-config.sh

### Set defaults mac os
chmod +x "${SCRIPT_DIR}/macos-settings.sh"
#shellcheck disable=SC1091
source "${SCRIPT_DIR}/macos-settings.sh"

### Clone and set dotfiles ###
for pattern in \
	~/.config/nvim \
	~/.local/share/nvim \
	~/.config/lazygit \
	~/.zshrc* \
	~/.zprofile* \
	~/.zsh_history* \
	~/.zsh_sessions/ \
	~/.zshrc \
	~/.zshenv \
	~/.hammerspoon \
	~/.finicky.js \
	~/.config/pi \
	~/.orbstack/vmconfig.json \
	"$HOME/Library/Application Support/hex/settings.json"; do
	rm -rf "$pattern" 2>/dev/null
done

# ~/.orbstack holds runtime state (sockets, logs, ssh keys). Make sure it exists
# as a real directory so stow only links vmconfig.json instead of folding the
# whole directory into the repo.
mkdir -p "$HOME/.orbstack"

# The Hex data directory holds history, logs, API tokens and GB of models.
# Make sure it exists as a real directory, so stow links only settings.json.
mkdir -p "$HOME/Library/Application Support/hex"

# Keep Claude's skill directory outside the checkout on a fresh install.
mkdir -p "${CLAUDE_CONFIG_DIR:-$HOME/.claude}"

# Keep Pi's writable state out of the repository before stowing its config.
"$ROOT_DIR/scripts/prepare-pi-home.sh"

# Change to root directory before running stow
cd "$ROOT_DIR" || exit
# shellcheck disable=SC2035
/opt/homebrew/bin/stow -R -t "$HOME" */ || exit 1
bash "$ROOT_DIR/scripts/link-terminal-browser-skill.sh" || exit 1

# Post commands
mise install
mise exec -- "$ROOT_DIR/scripts/apply-pi-settings.sh"
mise exec -- "$ROOT_DIR/scripts/sync-pi-packages.sh"
mise exec -- "$ROOT_DIR/scripts/sync-codex-plugins.sh"
mise exec -- bat cache --build

### Rex over SSH: link the rex binary into ~/.local/bin ###
bash "$ROOT_DIR/scripts/setup-rex.sh"

### SSH server: Remote Login on, SSH keys only (needs sudo) ###
bash "$ROOT_DIR/scripts/setup-ssh-server.sh" || echo "setup-ssh-server failed. Add a key to ~/.ssh/authorized_keys and run it again."
