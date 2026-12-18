-- Rex configuration: key bindings and custom actions.
-- Appearance (theme, font, tab layout) is not read from this file. Rex keeps it in the
-- macOS preferences domain com.superlogical.rex, which scripts/macos-settings.sh writes.
-- The Rex server reads this file and sends the bindings to every client (Mac, iPhone, iPad).
-- Run `rex config reload` (or press cmd+shift+r) after you change this file.

local TERMINAL = "com.superlogical.terminal"

-- A command block gets a login PATH without ~/.local/bin, because only an interactive zsh
-- loads .zshrc. Call mise by its full path. `mise exec` then puts every mise tool on PATH.
-- A shell command, not a path: the pane runs on the server of the session, which can be
-- another machine (a sandbox reached over ssh) with another $HOME. Its shell expands it.
local MISE = '"$HOME/.local/bin/mise"'

-- Prefix for the tmux-style bindings. It works on every client:
--   Mac:    tap Caps Lock (Karabiner sends ctrl+b; hold stays Hyper for AeroSpace).
--   iPhone: a ctrl+b key in the Key Bar (Settings > Keyboard > Shortcut Groups).
--   iPad:   ctrl+b on the hardware keyboard (Caps Lock can be set to Control in iPadOS).
-- It is not ctrl+space: macOS and iPadOS both use that key to change the input source.
local PREFIX = "ctrl+b"

local function prefixed(key, action, args)
	rex.bind(PREFIX .. ">" .. key, action, args)
end

-- Return the directory of the focused terminal. The shell does not report its directory
-- (no OSC 7), so read it from the foreground process first.
local function focused_cwd()
	local proc = rex.block.call(TERMINAL, "process", {})
	if proc then
		if proc.foreground and proc.foreground.cwd then
			return proc.foreground.cwd
		end
		for _, ancestor in ipairs(proc.ancestors or {}) do
			if ancestor.cwd then
				return ancestor.cwd
			end
		end
	end
	local reported = rex.block.call(TERMINAL, "pwd", {})
	return reported and reported.pwd or nil
end

-- Modules in folders beside this file, such as info/init.lua, load with require("info").
package.path = os.getenv("HOME") .. "/.config/rex/?/init.lua;" .. package.path
local info = require("info")

-- Info pane: battery, host, IP, and the Claude and Codex plan limits. See info/init.lua.
-- cmd+alt+i is a direct key without the prefix.
info.setup({ keys = { PREFIX .. ">i", "cmd+alt+i" } })

-- lazygit in a floating pane that covers the window, in the focused pane's directory.
-- The pane closes when lazygit exits.
rex.action({
	name = "lazygit_float",
	title = "lazygit (floating)",
	category = "Tools",
	keywords = "git lazygit popup",
	run = function(ctx)
		local _, err = rex.session.new_layer({
			-- The caller's tab, not the session's active tab. See info/init.lua.
			window_id = info.caller_window(ctx),
			bounds = { 0, 0, 1, 1 },
			focus = true,
			layout = rex.layout.block({
				flavor = TERMINAL .. ".shell",
				options = {
					command = { "/bin/sh", "-c", "exec " .. MISE .. " exec -- lazygit" },
					cwd = focused_cwd(),
				},
			}),
		})
		if err then
			rex.log("error", "lazygit_float: " .. tostring(err) .. " (session " .. tostring(ctx.session_id) .. ")")
		end
	end,
})

-- Reload this file.
rex.bind("cmd+shift+r", "client.config.reload")

-- Direct key for lazygit, without the prefix.
rex.bind("cmd+alt+g", "lazygit_float")

-- The bindings after the prefix are the tmux defaults. Rex matches the unshifted key, so
-- a symbol is written as shift plus its key on a US layout.

-- Panes: split (% and "), focus (arrows, o), resize (alt+arrows), zoom, close.
-- Resize is not on ctrl+arrows, the other tmux default: macOS uses them for Mission Control.
prefixed("shift+5", "pane.split.right") -- %
prefixed("shift+'", "pane.split.down") -- "
for _, direction in ipairs({ "left", "down", "up", "right" }) do
	prefixed(direction, "pane.focus." .. direction)
	prefixed("alt+" .. direction, "pane.resize", { direction = direction })
end
prefixed("o", "pane.focus_next")
prefixed("z", "pane.zoom")
prefixed("x", "pane.close")

-- Tabs: new, next, previous, go to 1-9, rename (,), close (&).
prefixed("c", "client.tab.new")
prefixed("n", "client.tab.next")
prefixed("p", "client.tab.previous")
for i = 1, 9 do
	prefixed(tostring(i), "client.tab.goto", { index = i })
end
prefixed(",", "client.tab.rename")
prefixed("shift+7", "client.tab.close") -- &

-- Sessions: switch, rename ($), previous and next (( and )). tmux has no key for a new
-- session, so shift+s stays.
prefixed("s", "session.switch")
prefixed("shift+4", "session.rename") -- $
prefixed("shift+9", "session.previous") -- (
prefixed("shift+0", "session.next") -- )
prefixed("shift+s", "session.new")

-- Browser in a pane on the right of the focused pane, with the link from the clipboard.
-- The pane cannot read the clipboard: Rex does not answer an OSC 52 query, and the pane
-- can run on another machine. So the pane waits for a paste and the client pastes into it.
-- The paste can come before the pane asks for bracketed paste, so the script reads both
-- forms: with the markers ESC[200~ and ESC[201~, and without them.
-- Only an http or https link opens a page. Other text can be a secret, and the browser
-- must not get it. The script runs on bash 3.2 (macOS), so each timeout is a whole number.
local BROWSER_SCRIPT = [=[
esc=$(printf '\033')
url=
if IFS= read -rs -t 3 -n 1 first; then
	if [ "$first" = "$esc" ]; then
		IFS= read -rs -t 3 -d '~' _
		IFS= read -rs -t 3 -d "$esc" url
		IFS= read -rs -t 1 -n 5 _
	else
		url=$first
		while IFS= read -rs -t 1 -n 1 char && [ -n "$char" ]; do
			url=$url$char
		done
	fi
fi
printf '\033[?2004l'
stty echo 2>/dev/null
case "$url" in
	*[[:space:]]*) exec terminal-browser open ;;
	http://* | https://*) exec terminal-browser open "$url" ;;
	*) exec terminal-browser open ;;
esac
]=]

-- Ask for bracketed paste and stop the echo before the login shell starts. The login shell
-- is slow, and it is necessary because terminal-browser is in ~/.local/bin.
local BROWSER_START = "stty -echo 2>/dev/null; printf '\\033[?2004h'; exec /bin/bash -lc \"$1\""

-- Wait for some seconds. rex.sleep is not in every Rex server (the server in Rex for Mac
-- 1.0.1 has none), so the sleep program is the fallback. If both fail, there is no wait.
local function pause(seconds)
	if type(rex.sleep) == "function" then
		rex.sleep(seconds)
		return
	end
	local ok, err = pcall(rex.exec, { "sleep", tostring(seconds) })
	if not ok then
		rex.log("error", "pause: no wait, the sleep program did not start: " .. tostring(err))
	end
end

-- Seconds that browser_right waits before the paste. Increase it if the link goes to the
-- pane that had focus before, which can occur on a slow connection.
local PASTE_DELAY = 0.4

rex.action({
	name = "browser_right",
	title = "Browser on the right (clipboard link)",
	category = "Tools",
	keywords = "browser web url clipboard terminal-browser",
	run = function(ctx)
		local _, err = rex.call("session.new_split", {
			session_id = ctx.session_id,
			anchor_id = ctx.block_id,
			window_id = not ctx.block_id and info.caller_window(ctx) or nil,
			direction = "horizontal",
			side = "after",
			focus = true,
			layout = rex.layout.block({
				flavor = TERMINAL .. ".shell",
				label = "Browser",
				options = {
					command = { "/bin/sh", "-c", BROWSER_START, "sh", BROWSER_SCRIPT },
					cwd = focused_cwd(),
				},
			}),
		})
		if err then
			rex.log("error", "browser_right: " .. tostring(err) .. " (session " .. tostring(ctx.session_id) .. ")")
			return
		end
		-- pane.paste goes to the pane that the client has in focus, and it takes no target.
		-- Queued client actions run after this function returns. Wait first, so the client
		-- learns of the new pane and its focus. Without the wait, the paste went to the
		-- pane that had focus before.
		pause(PASTE_DELAY)
		rex.client.queue("pane.paste")
	end,
})

-- Tools.
prefixed("b", "browser_right")
prefixed("g", "lazygit_float")
prefixed("[", "pane.copy_mode.enter") -- Mac only
prefixed("r", "client.config.reload") -- Mac only

-- Press the prefix twice to send one ctrl+b to the program (page up in less and Vim).
prefixed(PREFIX, "pane.send_key", { key = PREFIX })
