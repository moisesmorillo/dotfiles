# Astra and Sol Default Routes

**Goal:** Use GPT-6.2 Astra for orchestration and GPT-6.2 Sol for execution in Pi and OpenCode.

**Scope:** Change the default workflow routes. Keep the OpenAI provider, reasoning levels, OpenCode review agents, title and small models, and Pi fast-mode support.

## Evidence

- The pilot confirmed Astra `medium` and Sol `high` in Pi. It confirmed Astra `medium` and Sol `xhigh` in OpenCode.
- OpenCode lists two config sources in this checkout: the global config and `opencode.jsonc`. Both set the general model today.
- The installed OpenCode config links to the main checkout directory. That checkout has work on another branch. Do not change the link or that branch.
- The installed Pi settings are a regular file. They can receive the routing changes without a checkout change.

## Steps

- [x] Change the route assertions in `tests/pi-settings.sh` before editing the settings. Check Pi session and subagent defaults, OpenCode plan and build, and both OpenCode general model values.
- [x] Run `bash tests/pi-settings.sh`. Confirm that the old model values fail the new assertions.
- [x] In `pi/.pi/agent/settings.json`, set the session model to `gpt-6.2-astra`. Set the default subagent model to `openai/gpt-6.2-sol` and add Astra's `medium` preference.
- [x] In `opencode/.config/opencode/opencode.json`, set `plan` and the general model to `openai/gpt-6.2-astra`. Set `build` to `openai/gpt-6.2-sol`.
- [x] In `opencode.jsonc`, set the general model to `openai/gpt-6.2-astra`. Update both README files to describe the new routes.
- [x] Run the shell tests, Lua lint, and `git diff --check`. Verify that the route changes leave auxiliary models and reasoning levels unchanged.
- Open a pull request. Apply the Pi route settings locally without replacing other local settings. OpenCode will use the new global routes once the linked checkout contains the change.
