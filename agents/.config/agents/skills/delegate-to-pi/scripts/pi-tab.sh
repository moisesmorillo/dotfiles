#!/usr/bin/env bash
set -euo pipefail
umask 077

fail() {
	printf '%s\n' "$1" >&2
	exit "${2:-1}"
}

scripts=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)
# Rex starts this command in the new tab. Do not depend on the Rex server's PATH.
if [[ ${1:-} == _run ]]; then
	run=$2 name=$3 model=$4 thinking=$5
	export PATH=$6
	cd "$7"
	shift 7
	for pair in "$@"; do export "${pair?}"; done
	unset SSH_AUTH_SOCK GH_TOKEN GITHUB_TOKEN DOCKER_HOST
	export GH_CONFIG_DIR="$run/gh" PI_REPORT="$run/report"
	if command -v docker >/dev/null && host=$(docker context inspect --format '{{.Endpoints.docker.Host}}'); then
		export DOCKER_HOST="$host"
	fi
	exec pi --fast --model "$model" --thinking "$thinking" --no-mcp --no-lens \
		--exclude-tools '*delegate*,*fusion*,*subagent*' --name "$name" --session-dir "$run/sessions" \
		--append-system-prompt "$scripts/../rules.md" -- "$(<"$run/task")"
fi

for tool in rex jq; do command -v "$tool" >/dev/null || fail "Missing $tool"; done
session=${REX_SESSION:?Run this command in Rex}
[[ $session != */* && $session != .* ]] || fail 'Invalid REX_SESSION'
root=${XDG_STATE_HOME:-$HOME/.local/state}/delegate-to-pi
[[ $root == /* ]] || fail 'Use an absolute state path'
state=$root/$session
mkdir -p "$state"
chmod 700 "$root" "$state"

windows() {
	rex window ls -s "$session" --json | jq -e '.windows | arrays'
}

load() {
	[[ -f $1 ]] || fail 'Unknown tab'
	window=$(jq -er .window_id "$1")
	block=$(jq -er '.block_ids[0]' "$1")
	run=$(jq -er .run "$1")
}

# A rename, a moved pane, or an extra pane cancels ownership.
owned() {
	jq -e --arg w "$window" --arg b "$block" --arg l "pi $name" '
		any(.[]; .window_id == $w and .label == $l and [.layers[].blocks[].block_id] == [$b])
	' <<< "$1" >/dev/null
}

running() {
	local process
	process=$(rex block call -s "$session" -b "$block" process) || fail 'Cannot inspect pi'
	jq -e '.last_exit == null' <<< "$process" >/dev/null
}

op=${1:-}
if [[ $op == status ]]; then
	list=$(windows)
	for file in "$state"/*.json; do
		[[ -f $file ]] || continue
		name=${file##*/}
		name=${name%.json}
		load "$file"
		status=closed
		if owned "$list"; then status=open; fi
		printf '%s\t%s\t%s\t%s\n' "$name" "$status" "$window" "$block"
	done
	exit 0
fi
name=${2:-}
LC_ALL=C
[[ $name =~ ^[a-z0-9-]+$ ]] || fail 'Use a name with lowercase letters, digits or hyphens'
file=$state/$name.json
if [[ $op == start ]]; then
	[[ $# -ge 4 && -f $4 && -s $4 ]] || fail 'Use start NAME WORKTREE PROMPT_FILE [--env KEY=VALUE]...'
	command -v pi >/dev/null || fail 'Missing pi'
	tree=$(cd -- "$3" && pwd -P) || fail 'Invalid worktree'
	# Git does not always know the default branch. Accept only linked worktree roots.
	[[ $(git -C "$tree" rev-parse --show-toplevel) == "$tree" && -f $tree/.git ]] || fail 'Use a linked worktree'
	git_dir=$(git -C "$tree" rev-parse --absolute-git-dir)
	common=$(git -C "$tree" rev-parse --path-format=absolute --git-common-dir)
	[[ $git_dir != "$common" ]] || fail 'Do not use the main checkout'
	mkdir "$file.lock" || fail 'Start in progress'
	trap 'rmdir "$file.lock"' EXIT
	if [[ -f $file ]]; then
		load "$file"
		list=$(windows)
		if jq -e --arg w "$window" 'any(.[]; .window_id == $w)' <<< "$list" >/dev/null; then
			fail 'Name already active'
		fi
	fi
	run=$(mktemp -d "$state/$name.XXXXXX")
	mkdir "$run/gh" "$run/sessions"
	cp -- "$4" "$run/task"
	shift 4
	args=(/bin/bash "$scripts/pi-tab.sh" _run "$run" "$name" "${PI_MODEL:-openai/gpt-6.3-astra}"
		"${PI_THINKING:-medium}" "$PATH" "$tree")
	while (( $# )); do
		[[ $1 == --env && ${2:-} =~ ^[a-zA-Z_][a-zA-Z_0-9]*= ]] || fail 'Use --env KEY=VALUE'
		args+=("$2")
		shift 2
	done
	created=$(rex window new -s "$session" "pi $name" -c "$tree" --keep-open --focus=false --json -- "${args[@]}")
	jq -e --arg run "$run" 'select(.window_id and .block_ids[0]) + {run:$run}' <<< "$created" > "$run/tab"
	mv "$run/tab" "$file"
	cat "$file"
	exit 0
fi

load "$file"
case $op in
wait)
	limit=${3-7200}
	[[ $limit =~ ^[0-9]+$ ]] || fail 'Use whole seconds'
	SECONDS=0
	while [[ ! -s $run/report ]]; do
		list=$(windows)
		owned "$list" || fail 'Tab closed or changed' 2
		running || [[ -s $run/report ]] || fail 'pi exited without a report' 3
		(( SECONDS < 10#$limit )) || [[ -s $run/report ]] || fail 'Timeout' 4
		sleep 1
	done
	cat "$run/report" ;;
send)
	[[ $# == 3 && -f $3 && -s $3 ]] || fail 'Use send NAME PROMPT_FILE'
	list=$(windows)
	owned "$list" || fail 'Tab closed or changed'
	running || fail 'No active pi tab'
	cp -- "$3" "$run/correction"
	rm -f "$run/report"
	rex send -s "$session" -b "$block" "Read the file correction beside \$PI_REPORT. Do that task and report again."
	rex send-key -s "$session" -b "$block" enter ;;
close)
	list=$(windows)
	owned "$list" || fail 'Tab closed or changed'
	rex window close -s "$session" "$window" ;;
*) fail 'Use start, wait, send, close or status' ;;
esac
