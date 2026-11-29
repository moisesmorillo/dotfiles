#!/usr/bin/env bash
set -euo pipefail
unset PLANNOTATOR_BROWSER

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT

fail() {
	echo "FAIL: $*" >&2
	exit 1
}

home="$TMP_DIR/home"
bin="$TMP_DIR/bin"
mkdir -p "$home" "$bin"
stow -d "$ROOT_DIR" -t "$home" plannotator || fail "Stow must install the browser launcher"

cat >"$bin/rex" <<'MOCK'
#!/usr/bin/env bash
set -euo pipefail
printf '%s\n' "$@" >"$ARG_LOG"
MOCK
cat >"$bin/terminal-browser" <<'MOCK'
#!/usr/bin/env bash
exit 0
MOCK
chmod +x "$bin/rex" "$bin/terminal-browser"

url="https://example.test/review?value=\$(touch \"$TMP_DIR/should-not-exist\");literal"
HOME="$home" PATH="$bin:$PATH" ARG_LOG="$TMP_DIR/args" REX_SESSION='session with spaces/id' \
	"$home/.local/bin/plannotator-rex-browser" "$url" || fail "Launcher must open the Rex review window"
expected="$TMP_DIR/expected"
printf '%s\n' window new -s 'session with spaces/id' Plannotator --shell=none -- \
	"$bin/terminal-browser" open --no-merge "$url" >"$expected"
diff -u "$expected" "$TMP_DIR/args" || fail "Launcher must pass literal arguments to the selected Rex session"
[[ ! -e "$TMP_DIR/should-not-exist" ]] || fail "Launcher must not evaluate URL shell text"

hook="$ROOT_DIR/zsh/.zsh_plannotator"
# shellcheck disable=SC2016
result=$(HOME="$home" PATH="$bin:$PATH" REX_SESSION='rex-session' BROWSER=keep-this zsh -c \
	'source "$1"; print -r -- "${PLANNOTATOR_BROWSER-unset}"; print -r -- "$BROWSER"' zsh "$hook")
[[ "$result" == "$home/.local/bin/plannotator-rex-browser"$'\n'keep-this ]] ||
	fail "Rex sessions must use the local launcher without changing BROWSER"

# shellcheck disable=SC2016
result=$(HOME="$home" PATH="$bin:$PATH" env -u REX_SESSION zsh -c \
	'source "$1"; print -r -- "${PLANNOTATOR_BROWSER-unset}"' zsh "$hook")
[[ "$result" == unset ]] || fail "Non-Rex shells must keep normal browser selection"

# shellcheck disable=SC2016
result=$(HOME="$home" PATH="$bin:$PATH" REX_SESSION='rex-session' PLANNOTATOR_BROWSER=none zsh -c \
	'source "$1"; print -r -- "$PLANNOTATOR_BROWSER"' zsh "$hook")
[[ "$result" == none ]] || fail "Keep an explicit none setting"

missing="$TMP_DIR/missing-terminal-browser"
mkdir -p "$missing"
cp "$bin/rex" "$missing/rex"
# shellcheck disable=SC2016
result=$(HOME="$home" PATH="$missing:/bin:/usr/bin" REX_SESSION='rex-session' zsh -c \
	'source "$1"; print -r -- "${PLANNOTATOR_BROWSER-unset}"' zsh "$hook")
[[ "$result" == unset ]] || fail "Do not set the launcher without Terminal Browser"

missing="$TMP_DIR/missing-rex"
mkdir -p "$missing"
cp "$bin/terminal-browser" "$missing/terminal-browser"
# shellcheck disable=SC2016
result=$(HOME="$home" PATH="$missing:/bin:/usr/bin" REX_SESSION='rex-session' zsh -c \
	'source "$1"; print -r -- "${PLANNOTATOR_BROWSER-unset}"' zsh "$hook")
[[ "$result" == unset ]] || fail "Do not set the launcher without Rex"

echo 'PASS: Rex session targeting, literal URL arguments, explicit browser setting, non-Rex behavior, and dependency checks'
