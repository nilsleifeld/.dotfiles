-- Follows theme.sh: reads ~/.local/state/theme/current and switches live.

local state_dir = (os.getenv("XDG_STATE_HOME") or (os.getenv("HOME") .. "/.local/state")) .. "/theme"

local function system_mode()
	local f = io.open(state_dir .. "/current", "r")
	if not f then
		return "dark"
	end
	local m = f:read("*l")
	f:close()
	return m == "light" and "light" or "dark"
end

-- Darker than stock Tokyonight Day for more contrast, same values as the other *-light files
local light_colors = {
	fg = "#1f366c",
	fg_dark = "#3d4a7a",
	fg_gutter = "#8c8e94",
	comment = "#5a628b",
	dark3 = "#6b73a4",
	dark5 = "#5a628b",
	blue = "#145aba",
	cyan = "#006485",
	magenta = "#7920ed",
	purple = "#7920ed",
	green = "#4b6431",
	teal = "#33665f",
	yellow = "#735933",
	orange = "#904b00",
	red = "#ba093c",
}

local current = "dark"

local function apply(mode)
	current = mode
	vim.cmd.colorscheme(mode == "light" and "tokyonight-day" or "tokyonight-night")
	vim.cmd.hi("Comment gui=none")
end

return {
	"folke/tokyonight.nvim",
	lazy = false, -- make sure we load this during startup if it is your main colorscheme
	priority = 1000, -- make sure to load this before all the other start plugins
	config = function()
		require("tokyonight").setup({
			on_colors = function(c)
				if current == "light" then
					for k, v in pairs(light_colors) do
						c[k] = v
					end
				end
			end,
		})

		local mode = system_mode()
		apply(mode)

		vim.keymap.set("n", "<leader>t", function()
			mode = mode == "dark" and "light" or "dark"
			apply(mode)
		end, { desc = "Toggle colorscheme" })

		-- theme.sh replaces the file atomically (mv), so watch the directory
		vim.fn.mkdir(state_dir, "p")
		local watcher = vim.uv.new_fs_event()
		if watcher then
			watcher:start(state_dir, {}, function(_, filename)
				if filename ~= "current" then
					return
				end
				vim.schedule(function()
					local m = system_mode()
					if m ~= mode then
						mode = m
						apply(mode)
					end
				end)
			end)
		end
	end,
}
