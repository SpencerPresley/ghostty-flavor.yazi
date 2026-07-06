--- Apply a palette vars table to yazi's live theme object (`th`).
--- MUST run in a sync context (setup(), or via ya.sync from async).
---
--- Only the spots that ignore the terminal palette (or follow it badly) are
--- touched; everything yazi's preset already gets right is left alone. Want
--- different choices? Re-set any th.* value in init.lua AFTER setup() — later
--- assignments win.

local M = {}

--- Returns a list of theme groups that failed to apply (empty = all good),
--- so a future yazi renaming a section degrades gracefully instead of
--- breaking startup.
function M.apply(vars)
	local failed = {}
	local function try(group, fn)
		local ok = pcall(fn)
		if not ok then
			failed[#failed + 1] = group
		end
	end

	try("mgr", function()
		th.mgr.cwd = ui.Style():fg(vars.p6)
		th.mgr.border_style = ui.Style():fg(vars.p8)
		th.mgr.find_keyword = ui.Style():fg(vars.p3):bold():underline()
		th.mgr.find_position = ui.Style():fg(vars.p5):bold()
	end)
	-- Default is reverse-video: the hovered row becomes a solid block of its
	-- own text color. A neutral bright-black bar reads as "cursor" instead.
	try("indicator", function()
		th.indicator.parent = ui.Style():bg(vars.p8):bold()
		th.indicator.current = ui.Style():bg(vars.p8):bold()
		th.indicator.preview = ui.Style():underline()
	end)
	try("tabs", function()
		th.tabs.active = ui.Style():fg(vars.bg):bg(vars.p4):bold()
		th.tabs.inactive = ui.Style():fg(vars.p8)
	end)
	try("mode", function()
		th.mode.normal_main = ui.Style():fg(vars.bg):bg(vars.p4):bold()
		th.mode.normal_alt = ui.Style():fg(vars.p4):bg(vars.p8)
		th.mode.select_main = ui.Style():fg(vars.bg):bg(vars.p3):bold()
		th.mode.select_alt = ui.Style():fg(vars.p3):bg(vars.p8)
		th.mode.unset_main = ui.Style():fg(vars.bg):bg(vars.p1):bold()
		th.mode.unset_alt = ui.Style():fg(vars.p1):bg(vars.p8)
	end)

	return failed
end

return M
