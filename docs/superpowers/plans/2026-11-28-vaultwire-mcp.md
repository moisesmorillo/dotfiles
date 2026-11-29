# Vaultwire client configuration

Goal: Track the connection settings for Pi and Claude Code. Keep credentials and consent local.

- [x] Test the Pi entry and the Claude setup script with a temporary home and a mock Claude CLI in `tests/vaultwire-mcp.sh`. Cover a new user, repeat setup, an existing entry, invalid JSON, a nonempty `CLAUDE_CONFIG_DIR`, and CLI failure.
- [x] Add `vaultwire` to `pi/.pi/agent/mcp.json`. Preserve Backlog. Set the URL to `https://vaultwire.mmorillo.dev/mcp` and the OAuth scope to `vault:read`.
- [x] Add `scripts/setup-vaultwire-claude.sh`. Check the user server map without printing profile data. If the entry exists, keep it. Otherwise use `claude mcp add --transport http --scope user vaultwire` with the same URL. Do not start login.
- [x] Document setup in `README.md`. Explain the permission check and the local Pi file left by the manual installation. After merge, compare the local file with the tracked file before restoring the Stow link. Never link to a temporary worktree.
- [x] Run the new tests, ShellCheck, and `git diff --check`. Review the diff for secrets before the PR. Do not test OAuth or read any note while Vaultwire requests write or delete access.

## Plannotator launcher for Rex

- [x] Test Rex session selection, literal URL argument handling, explicit `PLANNOTATOR_BROWSER` values, non-Rex behavior, and missing dependencies with mocks. Clear inherited browser settings before each test.
- [x] Add a stowed Plannotator browser launcher and a zsh startup hook. Activate only inside Rex when the launcher, Rex, and Terminal Browser exist. Keep explicit values including `none`.
- [x] Launch `terminal-browser open --no-merge` inside a `Plannotator` Rex window. Pass the selected session ID and URL as separate arguments. Do not set global `BROWSER`.
- [x] Document the Rex launcher and run tests, ShellCheck, and `git diff --check`. Ignore the `tests/` Stow package and verify a fresh target. Do not request OAuth consent or approve a review.
