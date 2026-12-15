-- Info pane for Rex: battery, host, IP, and the Claude and Codex plan limits.
-- It opens info.sh (beside this file) in a floating pane. Press q in the pane to close it.
--
-- Use it from init.lua:
--   package.path = os.getenv("HOME") .. "/.config/rex/?/init.lua;" .. package.path
--   require("info").setup({ keys = { "ctrl+space>i", "cmd+alt+i" } })
--
-- Options:
--   keys    The keys or key sequences that open the pane. Leave it out to add no binding.
--   bounds  { x, y, width, height } as fractions of the window.
--   action  The name of the action. The default is "info_float".

local M = {}

local TERMINAL = "com.superlogical.terminal"

-- The directory of this file, so info.sh is found wherever the module is.
local function module_dir()
	local source = debug.getinfo(1, "S").source
	return source:match("^@(.*)/[^/]*$") or (os.getenv("HOME") .. "/.config/rex/info")
end

-- Return the window (tab) of the caller's focused block, or nil.
-- An action context has block_id but no window_id. With window_id = nil, new_layer uses
-- the session's active window. That can be a different tab than the one a client shows,
-- for example on an iPad, so the pane opens where nobody sees it.
function M.caller_window(ctx)
	if ctx.window_id then
		return ctx.window_id
	end
	if not ctx.block_id then
		return nil
	end
	local view = rex.call("session.view", { session_id = ctx.session_id })
	for _, window in ipairs(view and view.windows or {}) do
		for _, layer in ipairs(window.layers or {}) do
			for _, block in ipairs(layer.blocks or {}) do
				if block.block_id == ctx.block_id then
					return window.window_id
				end
			end
		end
	end
	return nil
end

local defaults = {
	keys = {},
	-- About 66 x 19 cells on a 161 x 46 Mac window: enough for the text in info.sh.
	bounds = { 0.29, 0.28, 0.42, 0.44 },
	action = "info_float",
}

function M.setup(opts)
	local config = {}
	for k, v in pairs(defaults) do
		config[k] = v
	end
	for k, v in pairs(opts or {}) do
		config[k] = v
	end
	local script = module_dir() .. "/info.sh"
	-- The pane runs on the server of the session, which can be another machine (a
	-- sandbox reached over ssh) with another $HOME. A path under this $HOME goes to the
	-- shell as "$HOME/...", so the server's shell resolves it against its own $HOME.
	local home = os.getenv("HOME")
	if home and script:sub(1, #home + 1) == home .. "/" then
		script = "$HOME" .. script:sub(#home + 1)
	end

	rex.action({
		name = config.action,
		title = "Info (battery, network, plan limits)",
		category = "Tools",
		keywords = "info battery ip network claude codex usage limits status",
		run = function(ctx)
			local _, err = rex.session.new_layer({
				window_id = M.caller_window(ctx),
				bounds = config.bounds,
				focus = true,
				layout = rex.layout.block({
					flavor = TERMINAL .. ".shell",
					label = "Info",
					options = { command = { "/bin/bash", "-c", 'exec /bin/bash "' .. script .. '"' } },
				}),
			})
			if err then
				rex.log("error", config.action .. ": " .. tostring(err) .. " (session " .. tostring(ctx.session_id) .. ")")
			end
		end,
	})

	for _, key in ipairs(config.keys) do
		rex.bind(key, config.action)
	end
end

return M
