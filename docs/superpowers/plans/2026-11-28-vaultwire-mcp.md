# Vaultwire client configuration

Goal: Track the connection settings for Pi and Claude Code. Keep credentials and consent local.

- [x] Test the Pi entry and the Claude setup script with a temporary home and a mock Claude CLI in `tests/vaultwire-mcp.sh`. Cover a new user, repeat setup, an existing entry, invalid JSON, and CLI failure.
- [x] Add `vaultwire` to `pi/.pi/agent/mcp.json`. Preserve Backlog. Set the URL to `https://vaultwire.mmorillo.dev/mcp` and the OAuth scope to `vault:read`.
- [x] Add `scripts/setup-vaultwire-claude.sh`. Check the user server map without printing profile data. If the entry exists, keep it. Otherwise use `claude mcp add --transport http --scope user vaultwire` with the same URL. Do not start login.
- [x] Document setup in `README.md`. Explain the permission check and the local Pi file left by the manual installation. After merge, compare the local file with the tracked file before restoring the Stow link. Never link to a temporary worktree.
- [x] Run the new tests, ShellCheck, and `git diff --check`. Review the diff for secrets before the PR. Do not test OAuth or read any note while Vaultwire requests write or delete access.
