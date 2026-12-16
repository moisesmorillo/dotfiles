---
name: delegate-to-pi
description: Use when the user asks to delegate to pi or Astra, says “delégalo a pi”,
  wants to save Claude usage, or asks to run an agent in a Rex tab.
---

# Delegate to pi

Claude owns the design, review and commit. The pi report is a claim, not proof.
This skill grants no permission to push, open a pull request, merge, deploy or take other external actions.
Get the user's permission for each such action in this repository.

## Prepare

Check `command -v pi`, `command -v rex`, `command -v jq` and `REX_SESSION`.
If a tool or the Rex session is missing, name it and stop.
Use one linked Git worktree, branch and unique name per parallel task. Use only `[a-z0-9-]` in names.

Decide the design first. Write a prompt file with the goal, exact files, constraints and checks.
Include the expected results. Give pi only local implementation work.
The script adds [rules.md](rules.md). Pi must not commit, push, open pull requests or access live systems.
The environment limits are not a sandbox. Use trusted repositories only.

## Example

Use the same Rex session for every command. Choose an approved base and a new path.

```bash
tab="${CLAUDE_CONFIG_DIR:-$HOME/.claude}/skills/delegate-to-pi/scripts/pi-tab.sh"
tree="$PWD/../parser-fix"
git worktree add -b bugfix/parser "$tree" HEAD
bash "$tab" start parser "$tree" "$prompt_file"
```

Save the window and block IDs. The tab opens without focus. The user can watch and type there.
Run `bash "$tab" wait parser 600` with the Bash tool in the background.
Set the tool timeout longer than the wait. Do not poll the terminal.

| Exit | Meaning | Action |
| --- | --- | --- |
| 0 | Report available | Review the work, including any blockers. |
| 1 | Command error | Check the error and `bash "$tab" status`. |
| 2 | Tab closed or changed | Check the worktree and the saved IDs. |
| 3 | Pi exited without a report | Inspect the tab for errors. |
| 4 | Timeout | Check the tab. Wait again if needed. Do not start a duplicate. |

## Review and finish

Check `git status --short`, the staged and unstaged diffs, and all new files in the worktree.
Run the checks again yourself. Give each unverified item in the report extra attention.
Do not accept a claim instead of evidence. Tell the user about any check that you cannot run.

For corrections, write a new file. Run `bash "$tab" send parser "$correction_file"` after the report.
This replaces the report on the next turn. Wait in the background and repeat the review.
After review, commit only the intended changes. Run `bash "$tab" close parser` only for the tab you opened.
Do not force a close if ownership changed. Remove the worktree only after the branch merges.

## Settings

`PI_MODEL` defaults to `openai/gpt-6.3-astra`. `PI_THINKING` defaults to `medium`.
Append `--env KEY=VALUE` to `start` for each extra variable. Do not supply secrets.
State, reports and pi sessions stay under `${XDG_STATE_HOME:-$HOME/.local/state}/delegate-to-pi/$REX_SESSION`.
