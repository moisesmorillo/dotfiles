#!/usr/bin/env bash
# Turn on the SSH server of this Mac and accept SSH keys only.
#
# Rex clients (the iPhone and iPad apps, or `rex -S ssh://user@host`) log in over SSH.
# This script turns on Remote Login and writes a sshd drop-in that turns off password
# and keyboard-interactive logins. sshd reads the first value it gets for a setting,
# and the main sshd_config includes sshd_config.d/* near its top. The "050-" prefix
# makes this file load before the "100-macos.conf" file from Apple.
#
# The keys that can log in are in ~/.ssh/authorized_keys. The script stops before it
# turns off passwords if that file has no valid key, so you cannot lock yourself out.
#
# It needs sudo. Safe to run again. Run it alone on a Mac that already has the dotfiles:
#   bash scripts/setup-ssh-server.sh
set -euo pipefail

DROPIN="/etc/ssh/sshd_config.d/050-dotfiles-keys-only.conf"
AUTHORIZED_KEYS="$HOME/.ssh/authorized_keys"

read -r -d '' DROPIN_CONTENT <<'EOF' || true
# Written by dotfiles/scripts/setup-ssh-server.sh. Do not edit: the script replaces it.
# SSH keys only. No password or keyboard-interactive (PAM password) logins.
PasswordAuthentication no
KbdInteractiveAuthentication no
PermitRootLogin no
EOF

if [ "$(uname)" != "Darwin" ]; then
	echo "setup-ssh-server: this script is for macOS only."
	exit 0
fi

# Lockout guard: a keys-only server needs at least one valid key.
if ! ssh-keygen -lf "$AUTHORIZED_KEYS" >/dev/null 2>&1; then
	echo "setup-ssh-server: $AUTHORIZED_KEYS has no valid key."
	echo "setup-ssh-server: add a public key first, then run this again. Nothing was changed."
	exit 1
fi
chmod 700 "$HOME/.ssh"
chmod 600 "$AUTHORIZED_KEYS"

# Write the drop-in only when its content changes.
if [ "$(sudo cat "$DROPIN" 2>/dev/null || true)" != "$DROPIN_CONTENT" ]; then
	printf '%s\n' "$DROPIN_CONTENT" | sudo tee "$DROPIN" >/dev/null
	sudo chmod 644 "$DROPIN"
	echo "setup-ssh-server: wrote $DROPIN"
else
	echo "setup-ssh-server: $DROPIN is up to date."
fi

# Check the full sshd configuration. Remove the drop-in if sshd rejects it.
if ! sudo sshd -t; then
	echo "setup-ssh-server: sshd rejected the configuration. Removing $DROPIN."
	sudo rm -f "$DROPIN"
	exit 1
fi

# Turn on Remote Login. launchd starts sshd for each new connection, so new logins
# use the new configuration without a restart.
if nc -z -G 2 127.0.0.1 22 >/dev/null 2>&1; then
	echo "setup-ssh-server: Remote Login is on."
elif sudo systemsetup -setremotelogin on >/dev/null 2>&1; then
	echo "setup-ssh-server: turned on Remote Login."
else
	echo "setup-ssh-server: could not turn on Remote Login. The terminal may need Full Disk Access."
	echo "setup-ssh-server: turn it on in System Settings > General > Sharing > Remote Login."
fi

echo "setup-ssh-server: keys that can log in:"
ssh-keygen -lf "$AUTHORIZED_KEYS"
