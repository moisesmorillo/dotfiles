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
stow -d "$ROOT_DIR" -t "$home" plannotator zsh || fail "Stow must install the browser launcher and shell setup"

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

url="https://example.test/review?value=\$(no-command)&other=literal#section"

# shellcheck disable=SC2016
result=$(HOME="$home" ZDOTDIR="$home" PATH="$bin:$PATH" REX_SESSION='rex-session' BROWSER=keep-this zsh -lc \
	'print -rl -- "${PLANNOTATOR_BROWSER-unset}" "$BROWSER"')
[[ "$result" == "$home/.local/bin/plannotator-rex-browser"$'\n'keep-this ]] ||
	fail "A non-interactive Rex login shell must select the launcher without changing BROWSER"
HOME="$home" PATH="$bin:$PATH" ARG_LOG="$TMP_DIR/args" REX_SESSION='session with spaces/id' \
	"$home/.local/bin/plannotator-rex-browser" "$url" || fail "Launcher must open the Rex review window"
expected="$TMP_DIR/expected"
printf '%s\n' window new -s 'session with spaces/id' Plannotator --shell=none -- \
	"$bin/terminal-browser" open --no-merge "$url" >"$expected"
diff -u "$expected" "$TMP_DIR/args" || fail "Launcher must pass literal arguments to the selected Rex session"
HOME="$home" PATH="$bin:$PATH" ARG_LOG="$TMP_DIR/args" REX_SESSION='session with spaces/id' \
	"$home/.local/bin/plannotator-rex-browser" --web "$url" || fail "The explicit web command must open a Rex window"
printf '%s\n' window new -s 'session with spaces/id' Browser --shell=none -- \
	"$bin/terminal-browser" open --no-merge "$url" >"$expected"
diff -u "$expected" "$TMP_DIR/args" || fail "The web command must pass one URL to the selected Rex session"

rm "$TMP_DIR/args"
for invalid in 'file:///tmp/test.html' 'my-app://auth' '--split' 'https://' 'https://example.test/a b' \
	$'https://example.test/\033shell'; do
	if HOME="$home" PATH="$bin:$PATH" ARG_LOG="$TMP_DIR/args" REX_SESSION='rex-session' \
		"$home/.local/bin/plannotator-rex-browser" --web "$invalid" 2>/dev/null; then
		fail "The web command must reject invalid or non-web input"
	fi
done
if HOME="$home" PATH="$bin:$PATH" ARG_LOG="$TMP_DIR/args" REX_SESSION='rex-session' \
	"$home/.local/bin/plannotator-rex-browser" 'file:///tmp/test.html' 2>/dev/null; then
	fail "The Plannotator launcher must reject file URLs"
fi
[[ ! -e "$TMP_DIR/args" ]] || fail "The launcher must reject invalid input before it calls Rex"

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

echo 'PASS: Rex login shell, explicit web command, literal URL arguments, input checks, and browser selection'
