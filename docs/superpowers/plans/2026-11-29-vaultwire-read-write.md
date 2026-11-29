# Vaultwire read and write access

- [x] Change `tests/vaultwire-mcp.sh` to expect the exact string `vault:read vault:write`. Check that the test fails before the configuration change.
- [x] Set that scope in `pi/.pi/agent/mcp.json`. Keep the endpoint and all other servers unchanged.
- [x] Update `README.md` for both clients. Claude Code uses its existing user entry. Its `--scope user` flag selects a profile, not OAuth permissions.
- [x] Explain manual consent. Keep read and write selected. Clear delete before approval. Cancel if delete cannot be excluded. The Vaultwire consent form selects optional scopes by default.
- [x] Run the Vaultwire test and diff checks. Do not grant consent, change a note, or store credentials in the repository.
