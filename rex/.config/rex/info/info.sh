#!/bin/bash
# Info pane for Rex: battery, host, IP, and the Claude and Codex plan limits.
# info/init.lua opens it in a floating pane. It refreshes every 30 seconds.
# Press r to refresh now, q to close.
#
# Plan limits: each plan has two sources. The script uses the first one that works.
#   Claude: 1. The usage endpoint of claude.ai, with the Claude Code login from the keychain.
#           2. The cache that ~/.claude/statusline.sh writes from the statusline data.
#   Codex:  1. The usage endpoint of ChatGPT, with the Codex login in ~/.codex/auth.json.
#           2. The rate_limits records in the Codex CLI session files.
# Anthropic and OpenAI do not document these endpoints, so the fallbacks stay.
# The script never renews a login token: a renewal changes the refresh token, and then
# Claude Code or Codex loses its login. Each tool renews its own token when it runs.
set -uo pipefail

readonly CACHE_DIR="${XDG_CACHE_HOME:-$HOME/.cache}/rex-info"
readonly CLAUDE_STATUSLINE_CACHE="${XDG_CACHE_HOME:-$HOME/.cache}/claude/rate-limits.json"
readonly CODEX_HOME_DIR="${CODEX_HOME:-$HOME/.codex}"
readonly REFRESH_SECONDS=30
# Ask the usage endpoints at most once in this time, for each plan.
readonly API_MAX_AGE=120
# The public IP comes from an external service, so keep it for 5 minutes.
readonly PUBLIC_IP_MAX_AGE=300

# Rose Pine colors, the same as ~/.claude/statusline.sh.
readonly TEXT=$'\033[38;2;224;222;244m'
readonly SUBTLE=$'\033[38;2;110;106;134m'
readonly MUTED=$'\033[38;2;144;140;170m'
readonly LOVE=$'\033[38;2;235;111;146m'
readonly GOLD=$'\033[38;2;246;193;119m'
readonly PINE=$'\033[38;2;49;116;143m'
readonly FOAM=$'\033[38;2;156;207;216m'
readonly IRIS=$'\033[38;2;196;167;231m'
readonly BOLD=$'\033[1m'
readonly RESET=$'\033[0m'

################################################################################
# Format helpers
################################################################################

# Color for a percentage: pine below 60, gold below 85, love from 85.
level_color() {
	if [ "$1" -ge 85 ]; then
		printf '%s' "$LOVE"
	elif [ "$1" -ge 60 ]; then
		printf '%s' "$GOLD"
	else
		printf '%s' "$PINE"
	fi
}

# A 16-cell bar for a percentage from 0 to 100.
bar() {
	local pct=$1 width=16 filled i out=""
	filled=$((pct * width / 100))
	for ((i = 0; i < width; i++)); do
		if [ "$i" -lt "$filled" ]; then out+="█"; else out+="░"; fi
	done
	printf '%s%s%s%s' "$(level_color "$pct")" "${out:0:filled}" "$SUBTLE" "${out:filled}"
}

# Seconds as a short duration: 4d 6h, 3h 12m or 7m.
duration() {
	local s=$1
	if [ "$s" -ge 86400 ]; then
		printf '%dd %dh' $((s / 86400)) $((s % 86400 / 3600))
	elif [ "$s" -ge 3600 ]; then
		printf '%dh %dm' $((s / 3600)) $((s % 3600 / 60))
	else
		printf '%dm' $((s / 60))
	fi
}

# Age of a file in seconds. A missing file is very old.
file_age() {
	local mtime
	# GNU stat (Linux) takes -c %Y. BSD stat (macOS) rejects -c and takes -f %m.
	# Try GNU first: GNU stat accepts -f too, but prints file system data with it.
	mtime=$(stat -c %Y "$1" 2>/dev/null || stat -f %m "$1" 2>/dev/null)
	case "$mtime" in
	'' | *[!0-9]*) echo 999999999 ;; # Missing, or removed after a failed stat: very old.
	*) echo $(($(date +%s) - mtime)) ;;
	esac
}

################################################################################
# Battery, host and IP
################################################################################

battery_line() {
	local batt pct icon source remaining
	# Only macOS has pmset. A Linux server, such as a sandbox, has no battery to show.
	command -v pmset >/dev/null 2>&1 || return 0
	batt=$(pmset -g batt)
	pct=$(grep -oE '[0-9]+%' <<<"$batt" | head -n 1)
	case "$batt" in
	*"AC Power"*) icon="⚡" source="AC power" ;;
	*) icon="🔋" source="battery" ;;
	esac
	remaining=$(grep -oE '[0-9]+:[0-9]+ remaining' <<<"$batt")
	printf '  %s  %sBattery%s   %s%s%s · %s%s\n' "$icon" "$TEXT" "$RESET" "$BOLD" "${pct:-?}" "$RESET" \
		"$source" "${remaining:+ · $remaining}"
}

# Print the public IP. The cache file holds "LOCAL_IP PUBLIC_IP". Ask the service again
# when the file is older than PUBLIC_IP_MAX_AGE or the local IP changed (a new network).
public_ip() {
	local local_ip=$1 file="$CACHE_DIR/public-ip" cached_local="" cached_public="" fresh
	[ -s "$file" ] && read -r cached_local cached_public <"$file"
	if [ "$(file_age "$file")" -le "$PUBLIC_IP_MAX_AGE" ] && [ "$cached_local" = "$local_ip" ] &&
		[ -n "$cached_public" ]; then
		printf '%s' "$cached_public"
		return
	fi
	fresh=$(curl -fsS --max-time 3 https://api.ipify.org 2>/dev/null | grep -E '^[0-9a-f.:]+$')
	if [ -n "$fresh" ]; then
		mkdir -p "$CACHE_DIR" && printf '%s %s\n' "$local_ip" "$fresh" >"$file"
		printf '%s' "$fresh"
	elif [ "$cached_local" = "$local_ip" ]; then
		# The service did not answer. Show the old value for the same network.
		printf '%s' "$cached_public"
	fi
}

host_lines() {
	local iface local_ip ts_ip pub_ip
	printf '  🖥  %sHost%s      %s\n' "$TEXT" "$RESET" "$(scutil --get LocalHostName 2>/dev/null || hostname -s)"
	# The interface of the default route, such as en0 for Wi-Fi.
	iface=$(route -n get default 2>/dev/null | awk '/interface:/ { print $2 }')
	local_ip=$([ -n "$iface" ] && ipconfig getifaddr "$iface" 2>/dev/null)
	# Linux has no route get or ipconfig. Ask ip for the route to a public address.
	if [ -z "$iface" ] && command -v ip >/dev/null 2>&1; then
		read -r iface local_ip < <(ip -4 route get 1.1.1.1 2>/dev/null |
			awk '{ for (i = 1; i < NF; i++) { if ($i == "dev") d = $(i + 1); if ($i == "src") s = $(i + 1) } } END { print d, s }')
	fi
	printf '  🌐  %sIP%s        %s%s%s' "$TEXT" "$RESET" "$BOLD" "${local_ip:-offline}" "$RESET"
	[ -n "$iface" ] && printf ' %s(%s)%s' "$SUBTLE" "$iface" "$RESET"
	if command -v tailscale >/dev/null 2>&1; then
		# Keep only a Tailscale address (100.x). The command prints an error when it is stopped.
		ts_ip=$(tailscale ip -4 2>/dev/null | grep -E '^100\.' | head -n 1)
		[ -n "$ts_ip" ] && printf ' · %sTailscale%s %s' "$MUTED" "$RESET" "$ts_ip"
	fi
	printf '\n'
	if [ -n "$local_ip" ]; then
		pub_ip=$(public_ip "$local_ip")
		printf '      %sPublic%s    %s\n' "$TEXT" "$RESET" "${pub_ip:-unknown}"
	fi
}

################################################################################
# Plan limits
#
# Each source prints one JSON object in this form, or nothing if it has no data:
#   {"source": "live", "updated_at": EPOCH, "plan": "max",
#    "windows": [{"name": "5h", "pct": 23.5, "resets_at": EPOCH}, ...], "note": "..."}
# A window with "pct": null has no usage yet (no active window).
################################################################################

# jq function: an ISO 8601 time, such as 2026-12-14T23:00:00.147+00:00, as epoch seconds.
readonly JQ_EPOCH='def epoch: if . == null then null
	else sub("\\.[0-9]+"; "") | sub("(\\+00:00|\\+0000)$"; "Z") | fromdateiso8601 end;'

# jq function: a window name from its length in minutes: 300 is 5h, 10080 is 7d.
readonly JQ_WINDOW_NAME='def window_name: if . % 1440 == 0 then "\(. / 1440)d" else "\(. / 60)h" end;'

# GET a usage endpoint. The headers come from stdin, so the token is not in the process list.
# Print the body on success. Print nothing and return 1 on any error, such as 401.
get_json() {
	local url=$1 body code
	body=$(curl -sS --max-time 4 -H @- -w '\n%{http_code}' "$url" 2>/dev/null) || return 1
	code=${body##*$'\n'}
	body=${body%$'\n'*}
	[ "$code" = "200" ] || return 1
	printf '%s' "$body"
}

# Run a source function, and keep its JSON in CACHE_DIR/NAME.json for API_MAX_AGE seconds.
cached_api() {
	local name=$1 fn=$2 file="$CACHE_DIR/$1.json" fresh
	if [ "$(file_age "$file")" -le "$API_MAX_AGE" ] && [ -s "$file" ]; then
		cat "$file"
		return
	fi
	fresh=$("$fn") || return 1
	[ -n "$fresh" ] || return 1
	mkdir -p "$CACHE_DIR" && printf '%s\n' "$fresh" >"$file.$$" && mv "$file.$$" "$file"
	printf '%s' "$fresh"
}

# Claude, source 1: the usage endpoint, with the Claude Code login. macOS keeps it in the
# keychain. Linux, such as a sandbox, keeps it in ~/.claude/.credentials.json.
claude_live() {
	local creds token expires_ms plan body
	creds=$(security find-generic-password -s "Claude Code-credentials" -w 2>/dev/null) ||
		creds=$(cat "${CLAUDE_CONFIG_DIR:-$HOME/.claude}/.credentials.json" 2>/dev/null) || return 1
	token=$(jq -r '.claudeAiOauth.accessToken // empty' <<<"$creds")
	expires_ms=$(jq -r '.claudeAiOauth.expiresAt // 0' <<<"$creds")
	plan=$(jq -r '.claudeAiOauth.subscriptionType // empty' <<<"$creds")
	# An expired token gets a 401. Claude Code renews it the next time it runs.
	[ -n "$token" ] && [ $((expires_ms / 1000)) -gt "$(date +%s)" ] || return 1
	body=$(printf 'Authorization: Bearer %s\nanthropic-beta: oauth-2025-04-20\n' "$token" |
		get_json https://api.anthropic.com/api/oauth/usage) || return 1
	jq -c --arg plan "$plan" --argjson now "$(date +%s)" "$JQ_EPOCH"'
		def win($name; $w): {name: $name, pct: ($w.utilization // null), resets_at: ($w.resets_at | epoch)};
		{source: "live", updated_at: $now, plan: $plan,
		 windows: [win("5h"; .five_hour // {}), win("7d"; .seven_day // {})]}' <<<"$body"
}

# Claude, source 2: the rate_limits that ~/.claude/statusline.sh saves.
claude_statusline() {
	[ -s "$CLAUDE_STATUSLINE_CACHE" ] || return 1
	jq -c '{source: "statusline", updated_at,
		windows: [{name: "5h", pct: .five_hour.used_percentage, resets_at: .five_hour.resets_at},
			{name: "7d", pct: .seven_day.used_percentage, resets_at: .seven_day.resets_at}]}' \
		"$CLAUDE_STATUSLINE_CACHE" 2>/dev/null
}

claude_data() {
	cached_api claude claude_live ||
		claude_statusline | jq -c '. + {note: "login expired: open Claude Code"}'
}

# Codex, source 1: the usage endpoint, with the Codex login (ChatGPT mode) in auth.json.
codex_live() {
	local auth="$CODEX_HOME_DIR/auth.json" token account body
	[ -s "$auth" ] || return 1
	token=$(jq -r '.tokens.access_token // empty' "$auth")
	account=$(jq -r '.tokens.account_id // empty' "$auth")
	[ -n "$token" ] || return 1
	body=$(printf 'Authorization: Bearer %s\nChatGPT-Account-Id: %s\nUser-Agent: codex-cli\n' \
		"$token" "$account" | get_json https://chatgpt.com/backend-api/wham/usage) || return 1
	jq -c --argjson now "$(date +%s)" "$JQ_WINDOW_NAME"'
		def win($w): {name: (($w.limit_window_seconds // 0) / 60 | floor | window_name),
			pct: $w.used_percent,
			resets_at: ($w.reset_at // (if $w.reset_after_seconds then $now + $w.reset_after_seconds else null end))};
		{source: "live", updated_at: $now, plan: .plan_type,
		 windows: [.rate_limit.primary_window, .rate_limit.secondary_window | select(. != null) | win(.)]}' \
		<<<"$body"
}

# Codex, source 2: the newest rate_limits record in the Codex CLI session files. Look at the
# 5 newest files, because a new session has no record before its first response.
codex_sessions() {
	local f record
	# shellcheck disable=SC2012 # The file names have no spaces or newlines.
	for f in $(ls -t "$CODEX_HOME_DIR"/sessions/*/*/*/rollout-*.jsonl 2>/dev/null | head -n 5); do
		# Read only the end of the file, because a long session file can be large.
		record=$(tail -c 2000000 "$f" | grep '"rate_limits":{' | tail -n 1)
		[ -n "$record" ] && break
	done
	[ -n "$record" ] || return 1
	# Older Codex versions give resets_in_seconds instead of resets_at.
	jq -c "$JQ_EPOCH$JQ_WINDOW_NAME"'
		(.timestamp | sub("Z$"; "+00:00") | epoch) as $t | .payload.rate_limits as $r
		| def win($w): {name: ($w.window_minutes | window_name), pct: $w.used_percent,
			resets_at: ($w.resets_at // (if $w.resets_in_seconds then $t + $w.resets_in_seconds else null end))};
		{source: "session files", updated_at: $t, plan: $r.plan_type,
		 windows: [$r.primary, $r.secondary | select(. != null) | win(.)]}' <<<"$record" 2>/dev/null
}

codex_data() {
	cached_api codex codex_live ||
		codex_sessions | jq -c '. + {note: "login expired: run codex"}'
}

# One plan window: "5h  ████░░░░  23%  resets in 3h 12m".
limit_line() {
	local name=$1 pct=$2 resets_at=$3 now=$4 rounded
	if [ "$pct" = "-" ]; then
		printf '  %s%-4s%s %s %s  0%%%s  %sno active window%s\n' "$MUTED" "$name" "$RESET" "$(bar 0)" \
			"$PINE" "$RESET" "$SUBTLE" "$RESET"
		return
	fi
	if [ "$resets_at" != "-" ] && [ "$resets_at" -le "$now" ]; then
		# The window ended after the data was read, so its usage is back to 0.
		printf '  %s%-4s%s %s %s  0%%%s  %sreset%s\n' "$MUTED" "$name" "$RESET" "$(bar 0)" \
			"$PINE" "$RESET" "$SUBTLE" "$RESET"
		return
	fi
	rounded=$(printf '%.0f' "$pct")
	printf '  %s%-4s%s %s %s%3d%%%s' "$MUTED" "$name" "$RESET" "$(bar "$rounded")" \
		"$(level_color "$rounded")" "$rounded" "$RESET"
	if [ "$resets_at" != "-" ]; then
		printf '  %sresets in %s%s' "$SUBTLE" "$(duration $((resets_at - now)))" "$RESET"
	fi
	printf '\n'
}

# A plan block: a title line, then one line for each window.
# Arguments: icon, icon color, title, JSON from a *_data function.
plan_lines() {
	local icon=$1 color=$2 title=$3 data=$4 now head source updated_at plan note name pct resets_at
	now=$(date +%s)
	printf '  %s%s%s  %s%s%s' "$color" "$icon" "$RESET" "$TEXT" "$title" "$RESET"
	if [ -z "$data" ]; then
		printf '\n  %sno data%s\n' "$SUBTLE" "$RESET"
		return
	fi
	# "-" marks a missing value, because read joins empty tab-separated fields.
	head=$(jq -r '[.source, .updated_at, .plan, .note] | map(. // "-" | tostring) | @tsv' <<<"$data")
	IFS=$'\t' read -r source updated_at plan note <<<"$head"
	[ "$plan" != "-" ] && [ -n "$plan" ] && printf ' %s%s%s' "$MUTED" "$plan" "$RESET"
	if [ "$source" = "live" ]; then
		printf '  %s● live%s' "$PINE" "$RESET"
	elif [ "$updated_at" != "-" ]; then
		printf '  %s%s, %s ago%s' "$SUBTLE" "$source" "$(duration $((now - updated_at)))" "$RESET"
	fi
	printf '\n'
	while IFS=$'\t' read -r name pct resets_at; do
		[ -n "$name" ] && limit_line "$name" "$pct" "$resets_at" "$now"
	done < <(jq -r '.windows[] | [.name, .pct, .resets_at] | map(. // "-" | tostring) | @tsv' <<<"$data")
	[ "$note" != "-" ] && printf '  %s%s%s\n' "$GOLD" "$note" "$RESET"
	return 0
}

################################################################################
# Main loop
################################################################################

draw() {
	local claude codex
	# Read the plan data before the screen is cleared, so the old screen stays while it loads.
	if command -v jq >/dev/null 2>&1; then
		claude=$(claude_data)
		codex=$(codex_data)
	fi
	printf '\033[2J\033[H'
	printf '\n  %s%sInfo%s  %s%s%s\n\n' "$BOLD" "$FOAM" "$RESET" "$MUTED" "$(date '+%a %d %b · %H:%M')" "$RESET"
	battery_line
	host_lines
	printf '\n'
	if ! command -v jq >/dev/null 2>&1; then
		printf '  %sInstall jq to see the plan limits.%s\n' "$LOVE" "$RESET"
	else
		plan_lines "✻" "$IRIS" "Claude plan" "$claude"
		printf '\n'
		plan_lines "◎" "$FOAM" "Codex plan" "$codex"
	fi
	printf '\n  %sq: close · r: refresh · every %ss%s' "$SUBTLE" "$REFRESH_SECONDS" "$RESET"
}

# Hide the cursor while the pane is open, and show it again on exit.
printf '\033[?25l'
trap 'printf "\033[?25h"' EXIT

while true; do
	draw
	key=""
	read -rsn1 -t "$REFRESH_SECONDS" key
	case "$key" in
	q | Q) break ;;
	r | R) rm -f "$CACHE_DIR/claude.json" "$CACHE_DIR/codex.json" ;;
	esac
done
