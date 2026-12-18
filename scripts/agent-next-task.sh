#!/usr/bin/env bash
# Start one pi session on the next ready Backlog.md subtask of a gate task.
# Rex: starts pi in a window pi-<gate> and sends the kickoff line. Inside a Rex pane the
# window goes to the caller's session. Elsewhere it goes to a session named pi.
# Checked against a live Rex server: the window, and that Rex reports pi in it. Not checked:
# a pi that shows a start screen and takes the first key for itself, and whether a new
# session takes the focus (rex new has no option for that).
# Set SKIP_PRECHECK=1 when a caller already ran the precheck.
set -euo pipefail

REPO="${1:?usage: agent-next-task.sh <repo-path> <gate-task-id> [kickoff-text]}"
GATE="${2:?usage: agent-next-task.sh <repo-path> <gate-task-id> [kickoff-text]}"
KICKOFF="${3:-Pick the next ready $GATE subtask and do it. Read the Session start section of AGENTS.md first.}"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PI_COMMAND="${PI_COMMAND:-pi --fast}"
REX_BIN="${REX_BIN:-rex}"
# How long to wait for pi to report to Rex before the kickoff is sent anyway.
PI_START_TIMEOUT="${PI_START_TIMEOUT:-30}"

if [ "${SKIP_PRECHECK:-0}" != "1" ]; then
	"$SCRIPT_DIR/backlog-next-task-precheck.sh" "$REPO" "$GATE"
fi

# --autostart=false: only ask. Without it, rex would start a server to answer itself.
if ! command -v "$REX_BIN" >/dev/null 2>&1 || ! "$REX_BIN" --autostart=false server status >/dev/null 2>&1; then
	echo "agent-next-task: no Rex server found. Start pi in $REPO and send: $KICKOFF" >&2
	exit 1
fi

name="pi-$GATE"
# A rex command that fails ends the script. Say which script it was.
trap 'echo "agent-next-task: could not start pi in Rex" >&2' ERR
if [ -n "${REX_BLOCK:-}" ]; then
	# shellcheck disable=SC2086
	out="$("$REX_BIN" window new "$name" -c "$REPO" --interactive --focus=false --json -- $PI_COMMAND)"
	block="$(jq -r '.block_ids[0] // empty' <<<"$out")"
else
	session="$("$REX_BIN" ls --json | jq -r '[.sessions[] | select(.label == "pi") | .session_id][0] // empty')"
	if [ -n "$session" ]; then
		# shellcheck disable=SC2086
		out="$("$REX_BIN" window new -s "$session" "$name" -c "$REPO" --interactive --focus=false --json -- $PI_COMMAND)"
		block="$(jq -r '.block_ids[0] // empty' <<<"$out")"
	else
		# shellcheck disable=SC2086
		out="$("$REX_BIN" new pi -c "$REPO" --window "$name" --interactive --json -- $PI_COMMAND)"
		block="$(jq -r '.initial_windows[0].block_ids[0] // empty' <<<"$out")"
	fi
fi
trap - ERR
[ -n "$block" ] || {
	echo "agent-next-task: rex returned no block: $out" >&2
	exit 1
}

# pi reports to Rex when it is up. Text sent before that goes to the shell that starts pi.
waited=0
until "$REX_BIN" block call -b "$block" program_status 2>/dev/null |
	jq -e '[.records[]?.app] | index("pi") != null' >/dev/null 2>&1; do
	[ "$waited" -lt "$PI_START_TIMEOUT" ] || break
	sleep 1
	waited=$((waited + 1))
done

# rex send adds no newline, so press Enter after the text.
"$REX_BIN" send -b "$block" "$KICKOFF" >/dev/null || true
"$REX_BIN" send-key -b "$block" enter >/dev/null || true
echo "agent-next-task: started pi in Rex window $name"
