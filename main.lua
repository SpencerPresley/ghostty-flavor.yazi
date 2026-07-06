--- ghostty-flavor.yazi — make yazi match the active Ghostty theme, live.
---
--- setup() reads `ghostty +show-config` (the resolved config — built-in
--- themes, custom themes, includes, all already applied by Ghostty) and
--- applies the palette straight to yazi's theme object. UI colors take
--- effect in the CURRENT launch. Re-sync a running yazi with
--- `plugin ghostty-flavor`. See README.md for setup and how it works.
---
--- Layout: this file is runtime wiring only. palette.lua (parsing) and
--- tmtheme.lua (rendering) are pure Lua with no yazi globals — tested by
--- tests/run.lua. theme.lua holds the th mutations.

local palette = require("ghostty-flavor.palette")
local tmtheme = require("ghostty-flavor.tmtheme")
local theme = require("ghostty-flavor.theme")

local M = {}

local CANDIDATES = { "ghostty", "/Applications/Ghostty.app/Contents/MacOS/ghostty" }

local function default_tmtheme_path()
	local base = os.getenv("XDG_CACHE_HOME") or (os.getenv("HOME") .. "/.cache")
	return base .. "/yazi-ghostty-flavor/tmtheme.xml"
end

local function show_config(explicit)
	local cands = explicit and { explicit } or CANDIDATES
	for _, bin in ipairs(cands) do
		local ok, output = pcall(function()
			return Command(bin):arg("+show-config"):stdout(Command.PIPED):stderr(Command.PIPED):output()
		end)
		if ok and output and output.status and output.status.success then
			return output.stdout
		end
	end
	return nil, "ghostty binary not found (looked for: " .. table.concat(cands, ", ") .. ")"
end

local function write_if_changed(path, content)
	local f = io.open(path, "r")
	if f then
		local existing = f:read("*a")
		f:close()
		if existing == content then
			return true
		end
	end
	local dir = path:match("^(.*)/[^/]+$")
	if dir then
		local mk = Command("mkdir"):arg("-p"):arg(dir):output()
		if not (mk and mk.status and mk.status.success) then
			return nil, "mkdir -p " .. dir .. " failed"
		end
	end
	local w, err = io.open(path, "w")
	if not w then
		return nil, "can't write " .. path .. ": " .. tostring(err)
	end
	w:write(content)
	w:close()
	return true
end

--- Read Ghostty, parse, and (unless disabled) refresh the tmTheme file.
--- Shared by setup() and entry(). Returns vars or nil, err.
local function compute_and_write(opts)
	local text, err = show_config(opts.ghostty)
	if not text then
		return nil, err
	end
	local vars, perr = palette.compute_vars(text)
	if not vars then
		return nil, perr
	end
	if opts.tmtheme ~= false then
		local ok, werr = write_if_changed(opts.tmtheme_path or default_tmtheme_path(), tmtheme.render(vars))
		if not ok then
			return nil, werr
		end
	end
	return vars
end

-- entry() runs async; theme mutation has to hop back onto the sync side.
local apply_in_sync = ya.sync(function(self, vars)
	return theme.apply(vars)
end)

--- Options (all optional):
---   ghostty      — path to the ghostty binary (default: autodetect)
---   ui           — false to skip live UI styling (tmTheme only)
---   tmtheme      — false to skip the tmTheme file (UI styling only)
---   tmtheme_path — where to write the tmTheme (default:
---                  $XDG_CACHE_HOME/yazi-ghostty-flavor/tmtheme.xml; keep
---                  your theme.toml syntect_theme line in sync with this)
function M:setup(opts)
	self.opts = opts or {}
	local vars, err = compute_and_write(self.opts)
	if not vars then
		ya.err("ghostty-flavor: " .. err)
		return
	end
	if self.opts.ui ~= false then
		local failed = theme.apply(vars)
		if #failed > 0 then
			ya.err("ghostty-flavor: some theme groups failed to apply: " .. table.concat(failed, ", "))
		end
	end
	ya.dbg('ghostty-flavor: applied theme "' .. vars.theme .. '"')
end

function M:entry(_)
	ya.dbg("ghostty-flavor: entry() fired")
	local opts = self.opts or {}
	local vars, err = compute_and_write(opts)
	if not vars then
		ya.notify({ title = "ghostty-flavor", content = tostring(err), level = "error", timeout = 5 })
		return
	end
	if opts.ui ~= false then
		apply_in_sync(vars)
	end
	ya.notify({
		title = "ghostty-flavor",
		content = 'synced to "' .. vars.theme .. '" — UI live now, previews on restart',
		level = "info",
		timeout = 5,
	})
end

return M
