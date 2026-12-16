#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
TMP_DIR=$(mktemp -d)
trap 'rm -rf "$TMP_DIR"' EXIT
export HOME="$TMP_DIR/home" XDG_STATE_HOME="$TMP_DIR/state files" REX_SESSION=first
export PATH="$TMP_DIR/bin:$PATH" FAKE="$TMP_DIR/rex"
unset CLAUDE_CONFIG_DIR PI_MODEL PI_THINKING
mkdir -p "$HOME/.claude" "$TMP_DIR/bin" "$FAKE"
cd "$TMP_DIR"
git init -q -b main repo
git -C repo worktree add -q --orphan -b task '../work tree'
git -C repo worktree add -q --orphan -b second ../other
printf 'first line\nsecond line\n' > 'task file'

fail() {
	echo "FAIL: $*" >&2
	exit 1
}

tab() {
	/bin/bash "$ROOT_DIR/agents/.config/agents/skills/delegate-to-pi/scripts/pi-tab.sh" "$@"
}

expect() {
	local code=$1 result=0
	shift
	tab "$@" >out 2>err || result=$?
	[[ $result == "$code" ]] || fail "$*: expected $code, got $result: $(<err)"
}

cat >bin/docker <<'SH'
#!/bin/bash
[[ $1 == context && $2 == inspect ]] && echo unix:///test.sock
SH
cat >bin/pi <<'SH'
#!/bin/bash
set -eu
[[ ! ${SSH_AUTH_SOCK+x}${GH_TOKEN+x}${GITHUB_TOKEN+x} && -d $GH_CONFIG_DIR ]]
[[ $DOCKER_HOST == unix:///test.sock && $EXTRA == 'two words' ]]
printf '%s\n' "$PI_REPORT" > "$FAKE/$REX_BLOCK.report"
printf '%s\n' "$*" > "$FAKE/$REX_BLOCK.args"
SH
cat >bin/rex <<'SH'
#!/bin/bash
set -eu
cd "$FAKE"
case "$1 $2" in
'window new')
	[[ $4 == "$REX_SESSION" && $* == *--focus=false* ]]
	label=$5
	n=$(mktemp -d tab.XXXXXX)
	export REX_BLOCK="b$n"
	jq -n --arg w "$n" --arg b "$REX_BLOCK" --arg l "$label" \
		'{window_id:$w,label:$l,layers:[{blocks:[{block_id:$b}]}]}' > "$n.json"
	while [[ $1 != -- ]]; do
		if [[ $1 == -c ]]; then cd "$2"; fi
		shift
	done
	shift
	"$@"
	jq -n --arg w "$n" --arg b "$REX_BLOCK" '{window_id:$w,block_ids:[$b]}' ;;
'window ls')
	shopt -s nullglob
	jq -s '{windows:.}' ./*.json </dev/null ;;
'window close') rm "$5.json" ;;
'block call')
	if [[ -f $6.exited ]]; then echo '{"last_exit":0}'; else echo '{}'; fi ;;
'send -s'|'send-key -s')
	[[ $# == 6 && $6 != *$'\n'* && ! -e $(<"$5.report") ]]
	printf '%s %s\n' "$1" "$6" >> "$5.input" ;;
*) exit 9 ;;
esac
SH
chmod +x bin/*
export SSH_AUTH_SOCK=dummy GH_TOKEN=dummy GITHUB_TOKEN=dummy
start=(start one 'work tree' 'task file' --env 'EXTRA=two words')
expect 0 "${start[@]}"
w=$(jq -er .window_id out)
b=$(jq -er '.block_ids[0]' out)
report=$(<"$FAKE/$b.report")
grep -q 'openai/gpt-6.3-astra' "$FAKE/$b.args" || fail model
expect 1 "${start[@]}"
expect 1 start bad repo 'task file'
expect 1 start bad "$TMP_DIR" 'task file'
for bad in '' '../bad' 'a b' 'A' 'x_y' 'a.b'; do
	expect 1 start "$bad" other 'task file'
done
expect 0 start two other 'task file' --env 'EXTRA=two words'
w2=$(jq -er .window_id out)
expect 0 status
grep -Fq "$w" out || fail status
grep -Fq "$w2" out || fail status
REX_SESSION=second expect 0 status
[[ ! -s out ]] || fail isolation
expect 4 wait one 0
touch "$FAKE/$b.exited"
expect 3 wait one 0
rm "$FAKE/$b.exited"
echo 'done' > "$report"
expect 0 wait one 0
grep -Fxq 'done' out || fail report
expect 0 send one 'task file'
[[ ! -e $report && $(wc -l < "$FAKE/$b.input") -eq 2 ]] || fail send
grep -Fxq 'send-key enter' "$FAKE/$b.input" || fail enter
cmp 'task file' "${report%/*}/correction" || fail 'Keep all lines'
expect 4 wait one 0
echo corrected > "$report"
expect 0 wait one 0
grep -Fxq corrected out || fail correction
mv "$FAKE/$w.json" original
jq '.label="unrelated"' original > "$FAKE/$w.json"
expect 1 close one
[[ -f $FAKE/$w.json ]] || fail ownership
mv original "$FAKE/$w.json"
expect 0 close one
[[ ! -e $FAKE/$w.json && -f $FAKE/$w2.json && -s $report ]] || fail close
rm "$FAKE/$w2.json"
expect 2 wait two 0
stow -d "$ROOT_DIR" -t "$HOME" agents
HOME="$HOME" bash "$ROOT_DIR/scripts/link-terminal-browser-skill.sh"
skill=delegate-to-pi
[[ $HOME/.claude/skills/$skill/SKILL.md -ef $HOME/.config/agents/skills/$skill/SKILL.md ]] || fail install
[[ ! -e $HOME/.agents/skills/$skill ]] || fail 'Claude only'
echo PASS
