# `~/.dotfiles`

<p align="center">
  <img src="screenshots/terminal.png" alt="Terminal Screenshot" width="800">
</p>

My personal dotfiles for macOS and GitHub Codespaces environments.

## ✨ Features

- 🔄 Cross-platform setup (macOS & GitHub Codespaces)
- 🧪 GitHub Actions for automated testing
- 🔧 Easy installation with environment detection
- 🛠️ Modular configuration with GNU Stow
- 🎨 Beautiful git diffs with Delta and Rose Pine theme
- 🤖 AI-powered development tools (Claude, Gemini, OpenCode)
- 📊 Modern CLI tools (bat, eza, yazi, btop)

## 🛠️ Tools & Configurations

### 🐚 ZSH

- Custom `.zshrc` configuration
- Various useful aliases and functions
- Integration with tools like `fzf`, `ripgrep`, and more

### 🔮 Neovim

- Full-featured development environment
- LSP integration with autocompletion
- Syntax highlighting and treesitter support
- Snacks for fuzzy finding
- Custom keybindings and plugins
- AI integration with Sidekick
- Cursor like features

### 🦖 Rex

- Terminal and multiplexer with sessions, vertical tabs and panes
- Key bindings in `rex/.config/rex/init.lua`
- Rose Pine theme, font and layout applied by `scripts/setup-rex.sh` (quit Rex first)

### 🚀 Starship

- Cross-shell customizable prompt
- Git status integration
- Runtime information

### 🍺 Homebrew

- Package management for macOS
- Customized Brewfile with essential software
- Automated installation of development tools

### 🐳 Docker & Lazydocker

- Custom Docker configuration
- Lazydocker for container management
- OrbStack as the container runtime on macOS
- OrbStack VM settings (CPU/RAM limits) versioned in `orbstack/` and linked to `~/.orbstack/vmconfig.json`
  - Note: OrbStack rewrites this file atomically, so any change made via the GUI or
    `orb config set` replaces the symlink with a regular file. To change a setting,
    edit `orbstack/.orbstack/vmconfig.json` in the repo, run `stow -R orbstack`, and
    restart OrbStack. If you did change it via GUI/CLI, copy the new value into the
    repo and re-run `stow -R orbstack` (delete the regular file first).

### 🗂️ Lazygit

- Terminal UI for Git commands
- Custom keybindings and themes
- Seamless Git workflow
- Integrated with delta for beautiful diffs

### 🎨 Delta

- Enhanced git diff viewer
- Side-by-side diffs with syntax highlighting
- Rose Pine theme integration
- Optimized for lazygit

### 🔄 Mise

- Runtime version manager
- Configuration for multiple languages
- Automatic version switching

### 🦇 Bat

- Modern `cat` replacement with syntax highlighting
- Line numbers and git integration
- Multiple theme support

### 📊 Btop

- Beautiful resource monitor
- System resource visualization
- Process management

### 📁 Eza

- Modern `ls` replacement with colors
- Tree view support
- Git integration

### 🗄️ Yazi

- Terminal file manager
- Fast and efficient navigation
- Preview support for multiple file types

### ⌨️ Karabiner

- Keyboard customization for macOS
- Complex key mappings
- Application-specific shortcuts

### 🔀 Finicky

- Sends every link to one Chrome profile (`cask "finicky"` in `brew/Brewfile.work`)
- Stow links `~/.finicky.js` from the `finicky` package
- `profile` is the local display name of the Chrome profile. Set that name to `Work` in
  `chrome://settings/manageProfile`

### 🧭 Herdr

- **herdr-app** is the desktop window for terminals and coding agents (`cask "herdr-app"` in
  `brew/Brewfile.base`). Stow links `settings.json` and the rose-pine theme from the `herdr-app` package.
- **herdr-core** (`hc`) runs the terminals. The cask does not include it, so `scripts/install-mac.sh` installs
  the pinned version with upstream's installer. A remote machine that runs its own hc needs the same version.
- **Tab names.** The shipped tab bar shows a tab's number (`1`, `2`) until you name it. The `auto-tabs` mod
  (from [jenthous/herdr-app-auto-tab-titles](https://github.com/jenthous/herdr-app-auto-tab-titles), MIT)
  shows the live terminal title instead, for example Claude Code's session title. A name you give a tab
  always wins. The layout `main-auto` is a copy of the shipped `main` that uses it. On a new Mac, press
  `ctrl-shift-l` once to select `main-auto`: the app keeps the active layout in its own state, not here.
- No plugins and no agent hooks: Claude Code and pi report their status over OSC 7501. Legacy herdr 0.9.x
  (the TUI) and its plugins are gone.

### 🤖 AI Tools

- **Claude CLI** - Claude AI integration
- **Gemini CLI** - Google Gemini integration
- **OpenCode** - AI coding assistant with Neovim integration (Toggle sidebar: `Ctrl+x` + `b`).
  The `plan` agent uses GPT-6.2 Astra at `medium`. The `build` agent uses GPT-6.2 Sol at `xhigh`.
- **Pi** - AI coding assistant. The session uses GPT-6.2 Astra at `medium`. Subagents default to GPT-6.2 Sol.
  Global instructions live in `pi/.pi/agent/AGENTS.md`: code changes always happen in a Git worktree under
  `~/.worktrees/<repo>/<branch>` via the superpowers `using-git-worktrees` skill, and finished branches are
  pushed and opened as pull requests by `finishing-a-development-branch`.

Reusable skills are owned by the separate `ai-engineering` repository. Pi and OpenCode register
`~/workspace/moisesmorillo/ai-engineering/skills` globally, so updating that repository updates both tools.

The dotfiles manage the Terminal Browser skill because it ships with the macOS tool setup.
Pi, Codex, Gemini CLI, Amp, and OpenCode can find it in `~/.agents/skills`.
Claude Code uses its own skills directory. Both paths use the same `SKILL.md`.
The installer links `delegate-to-pi` only for Claude Code. Use it for implementation tasks in visible Rex tabs.

Before updating an existing checkout, check `agents/.config/agents/skills/terminal-browser`.
If it is an untracked link into Homebrew `Caskroom`, remove only that link so Git can install the skill directory.
Keep any custom directory or file. After updating the checkout, run these commands:

```bash
stow -R -t "$HOME" agents && bash scripts/link-terminal-browser-skill.sh
```

The link script replaces known Homebrew links and keeps custom skills.
It also disables automatic vendor skill installation. If `terminal-browser setup` asks to install its skill, answer no.
Restart the agent tools to load the new description. In Pi, `/reload` also works.

Packages in `devcontainer/` are stowed only in a devcontainer. `install-mac.sh` gets nothing from that directory.
`devcontainer/terminal-browser` holds the Terminal Browser settings for the sandbox.
There the browser runs on Linux with no GPU and reaches the Mac through Rex over ssh, and `render.tiles` set to `on` makes scrolling smooth.
The CLI writes `settings.json` through the link, so a setting you change in the browser shows as a change in this repository.
The sandbox resets its checkout of this repository on every update, which removes a change that is not committed. Commit a setting here to keep it.

| Review | OpenCode | Pi |
| --- | --- | --- |
| Code | `/code-review [scope]` | `/prompt-workflow code-review [scope]` |
| Design | `/design-feasibility-review <document>` | `/prompt-workflow design-feasibility-review <document>` |

These commands use dedicated GPT-6.2 Sol review agents. OpenCode uses `medium` reasoning, and Pi uses `high`.
Pi's `/skill:...` commands load a skill in the current agent without a model change.

Pi package references in `pi/.pi/agent/settings.json` are intentionally unpinned so Pi can resolve current
releases when packages are installed or updated. Two scripts keep a machine in step with the repository:
`scripts/apply-pi-settings.sh` merges the managed keys into `~/.pi/agent/settings.json`, preserving
unrelated settings, and `scripts/sync-pi-packages.sh` runs `pi install` for every declared package that is
not yet installed. The installers run both, and the `fu` shell function runs them (plus `pi update
--extensions`) through `pi_sync` on every full update, so adding a package to the repository is enough for the
other machines to pick it up. Run `scripts/pi-status.sh` to compare declared package sources for missing,
extra or not-installed entries. Since refs are unpinned, it does not detect whether installed package
versions are current.

Pi fast mode defaults live in `pi/.pi/agent/extensions/pi-fast-lane.json`. Settings synchronization copies these
defaults to the writable `~/.pi/agent/extensions/pi-fast-lane.json` file and preserves unrelated local keys.
Stow ignores the repository config, so `/fast` runtime changes stay in the home file and normal Pi restarts keep
the selected state. A later settings sync restores the repository `desiredActive` value. Project configuration and
inherited child state keep the extension's precedence. Fast mode can increase usage cost. The Codex fast cost
multiplier defaults to 2.5. Subagents load pi-fast-lane through `subagents.defaultSubagentOnlyExtensions` in the
managed settings, so a child session runs fast when its parent does. The `pi` shell function in `zsh/.zsh_utils` starts
interactive runs with `--fast` and leaves package, update, config, auth and mcp subcommands unchanged. Set
`PI_FAST_DEFAULT=0` for one run without the flag.

Two more scripts start pi sessions from Backlog.md: `scripts/backlog-next-task-precheck.sh <repo> <gate>` exits 0 only when the next ready subtask of a gate task can start (no subtask in progress, no open feature pull request, no live pi session). `scripts/agent-next-task.sh <repo> <gate>` runs the precheck and starts pi with a one-line kickoff in Herdr.

The Pi routing defaults are in `pi/.pi/agent/settings.json`. The session uses `openai/gpt-6.2-sol` at `medium`.
Subagents use `openai/gpt-6.2-sol` at `medium` unless an agent overrides the model or reasoning level.
The worker role uses `medium` reasoning. The reviewer, oracle, code-review and design-review roles use `high`.
The final branch reviewer inherits the session model.

`openai/gpt-6.3-astra` is available for manual use at `medium`. Sol medium scored better in the 2026-12-08 and
2026-12-11 evaluations. Pi 1.8 does not include Astra 6.3 in its catalog, so `~/.pi/agent/models.json` adds it locally.

Installed Pi packages and what each one covers:

| Package | Role |
| --- | --- |
| `pi-subagents`, `pi-background-tasks`, `pi-btw` | Delegation, durable background shell tasks (`/bg`, `bg_run`), side conversations |
| `pi-web-access` | Web search, URL fetching, PDF and video extraction |
| `git:github.com/obra/superpowers` | Process skills: brainstorming, TDD, systematic debugging, worktrees, finishing branches |
| `@narumitw/pi-worktree` | Interactive `/worktree` manager (list, create, switch, remove, prune); root `~/.worktrees` |
| `pi-powerline-footer` | Powerline status bar (model, thinking, git, context %, cost); configured under `powerline` in settings |
| `pi-token-speed` | Live tokens/s and time-to-first-token while streaming, shown inside the powerline `extension_statuses` segment; configured under `tokenSpeed` in settings (`/tps` menu) |
| `@juicesharp/rpiv-ask-user-question` | Structured `ask_user_question` tool with typed options |
| `pi-lens` | LSP diagnostics, linters, formatters and type-checking after edits; config in `~/.pi-lens/config.json` and `.pi-lens.json` |
| `cc-safety-net` | Blocks destructive commands (`rm -rf`, force push, `git reset --hard`) and secret-file reads; rules in `.cc-safety-net/` |
| `@pi-unipi/notify` | Native macOS notifications (needs `terminal-notifier` from the Brewfile); config in `~/.unipi/config/notify/config.json` |
| `@plannotator/pi-extension` | Browser-based review of plans, markdown and diffs with annotations sent back to the agent (`/plannotator-annotate`, `/plannotator-review`, `/plannotator-last`); the `plannotator` tool is enabled through the stowed `~/.plannotator/config.json` |
| `agent-ste` | Enforces ASD-STE100 Simplified Technical English on file writes, commit messages and replies (hard rules block, soft rules warn); `ste_lint` tool, `/ste`, `/ste off`, `/ste strict`; optional per-rule config in a project `.ste.json` or `~/.config/ste/config.json` |
| `vaultwire-memory` | Project memory shared with Claude Code and Codex; connect each repository one time with `npx -y vaultwire-memory enroll` |

Claude Code and Codex use the same `vaultwire-memory` plugin. Claude Code declares it in
`claude/.claude/settings.json`. Codex keeps machine state in its `config.toml`, so
`scripts/sync-codex-plugins.sh` installs the plugin there. `install-mac.sh` and `fu` run that script. After each
plugin update, open `/hooks` in Codex and trust the hooks.

Plannotator is used only as a review surface, never in its plan mode, so it does not compete with the
superpowers planning and execution skills. Repositories opt in through their `AGENTS.md`: after the
`writing-plans` skill saves a plan, the agent opens it with the `plannotator` tool for human annotation, and
before `finishing-a-development-branch` it opens a code review of the branch diff. Feedback arrives as a
later message in the same session. The tool only exists in interactive sessions; agents without it (for
example Claude Code) fall back to presenting the plan and diff in the conversation.

In Rex, `.zprofile` and `.zshrc` use the same Plannotator browser setup. The login profile also covers Pi children that Rex starts in non-interactive login shells. Other local children inherit the setting from their Pi parent.

The setup selects `~/.local/bin/plannotator-rex-browser` when `REX_SESSION`, Rex, and Terminal Browser exist. It keeps explicit `PLANNOTATOR_BROWSER` values, including `none`. The launcher runs `terminal-browser open --no-merge` in a new window in the session named by `REX_SESSION`.

To open an ordinary web URL in that Rex session, enter this command in Pi:

```text
!~/.local/bin/plannotator-rex-browser --web 'http://localhost:3000/'
```

In a Rex shell or a Pi child's Bash tool, use the same command without `!`. To open a terminal link this way, copy its URL and pass it as one shell-quoted argument. Use this command only for web pages, not for sign-in flows.

Rex handles native terminal clicks on the client. Its URL-click event does not provide an opener override. The launcher does not change clicks, macOS `open`, `BROWSER`, sign-in handlers, or file handlers.

Start a new login shell and Pi session to load the setting. A process that bypasses the shell profiles needs to inherit the setting or set `PLANNOTATOR_BROWSER` explicitly. A child needs a UI and access to the Plannotator extension and tool to start a review.

`pi-token-speed` separates provider latency from harness latency: a low tokens/s while streaming means the
provider is slow, while a normal tokens/s on a long turn points at time-to-first-token, tool calls or subagent
orchestration. It renders through `ctx.ui.setStatus`, so it does not replace the powerline footer. Token counts
come from the provider's reported usage (`useProviderTokens`) instead of the one-token-per-delta heuristic.

A background task reported as `failed` means its command exited non-zero (for example a failing test
suite); it is not a plugin error. Default tasks are killed on `/reload`, `/new` and resume unless started
with `surviveReload: true`.

Task tracking uses [Backlog.md](https://github.com/MrLesk/Backlog.md) per repository (`backlog init` in the
project), installed through mise (`npm:backlog.md`) and exposed to Pi as the `backlog` MCP server in
`pi/.pi/agent/mcp.json`. Pi's native MCP support is used instead of `pi-mcp-adapter`: since Pi 1.1 MCP tools
are exposed lazily through `codemode`/`deferred`, so the adapter's context savings no longer apply; it would
only add prompts-as-commands, elicitation and keychain OAuth while disabling the built-in client.

#### Vaultwire MCP

Pi and Claude Code use the Vaultwire server at `https://vaultwire.mmorillo.dev/mcp`. Pi reads its entry and the `vault:read vault:write` OAuth scope from `pi/.pi/agent/mcp.json`. Claude Code has no local entry. It uses the Vaultwire connector of the claude.ai account (`claude.ai Vaultwire` in `/mcp`), so Claude web, mobile, and Claude Code share one connector. A local entry with the same URL hides that connector, so do not add one.

In both clients, approve only `vault:read` and `vault:write`. Clear `vault:delete` before approval. The Vaultwire consent form selects optional scopes by default, so check its selections. Cancel consent if you cannot exclude delete access.

Manual Pi setup can leave `~/.pi/agent/mcp.json` as a local file instead of a Stow link. After this change merges, compare that local file with `pi/.pi/agent/mcp.json` in the merged checkout. Keep any local settings you need, then restore the Stow link from the merged checkout. Do not link the file to a temporary worktree.

We keep the Pi setup lean and do not currently add these optional integrations:

- `@juicesharp/rpiv-todo`: session todo overlay; Backlog.md plus superpowers plans already cover tracking.
- `@narumitw/pi-plan-mode`: enforced read-only planning; superpowers brainstorming covers the workflow.
- `pi-interactive-shell`: useful for interactive long-running commands, but not needed in the current workflow.
- `@tmustier/pi-usage-extension`: adds usage analytics, which are not required here.
- `pi-claude-cli`: not applicable because Pi uses the `openai` provider.

`@juanibiapina/pi-extension-settings` is not installed, so no special package load order is required.

### 🔧 Development Tools

- **Git** - Global git configuration
- **Yamlfmt** - YAML formatter
- **Yamllint** - YAML linter
- **Network Utils** - Network debugging utilities

## 📥 Installation

### macOS

```bash
# Clone the repository
git clone https://github.com/moisesmorillo/dotfiles.git ~/.dotfiles
cd ~/.dotfiles

# Run the install script
chmod +x install.sh
./install.sh
```

### GitHub Codespaces

The dotfiles will be automatically installed when creating a new Codespace.

## 🧪 Testing

This repository includes GitHub Actions workflows to test the configuration:

- Shell script linting with ShellCheck
- YAML validation
- Cross-platform installation tests
- Lua type checking for Neovim configuration

## 📂 Structure

```
.
├── aerospace/    # Window Manager
├── agents/       # AI Agents
├── bat/          # Bat (cat replacement) config
├── borders/      # Borders Config
├── brew/         # Homebrew bundle files
├── btop/         # Btop resource monitor config
├── claude/       # Claude CLI config
├── delta/        # Delta git diff viewer config
├── eza/          # Eza (ls replacement) config
├── finicky/      # Finicky browser router config
├── gemini/       # Gemini CLI config
├── karabiner/    # Karabiner keyboard config
├── lazydocker/   # Lazydocker configuration
├── lazygit/      # Lazygit configuration
├── markdownlint/ # Markdown Linting
├── mise/         # Mise runtime manager config
├── network_utils/# Network utilities
├── nvim/         # Neovim configuration
├── opencode/     # OpenCode CLI config
├── rex/          # Rex terminal config and theme
├── scripts/      # Installation scripts
├── starship/     # Starship prompt config
├── yamlfmt/      # YAML formatter config
├── yamllint/     # YAML linter config
├── yazi/         # Yazi file manager config
└── zsh/          # ZSH configuration
```

## ⚖️ License

MIT 