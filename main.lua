--- ghostty-flavor.yazi — make yazi match the active Ghostty theme, live.
---
--- On every yazi launch, setup() reads `ghostty +show-config` (the resolved
--- config — built-in themes, custom themes, includes, all already applied by
--- Ghostty) and applies the palette straight to yazi's theme object (`th`).
--- UI colors take effect in the CURRENT launch: no flavor files, no lag.
--- Re-sync a running yazi with `plugin ghostty-flavor`.
---
--- Code-preview highlighting is the one thing that can't be set through `th`
--- (the async previewer doesn't see setup-time mutations — verified), so the
--- plugin keeps a generated tmTheme fresh at a STABLE path and you point one
--- static theme.toml line at it:
---
---   [mgr]
---   syntect_theme = "~/.cache/yazi-ghostty-flavor/tmtheme.xml"
---
--- setup() writes that file before the first preview renders, so this works
--- even on a fresh machine where the file doesn't exist yet.
---
--- Why not just the terminal palette? Yazi's defaults follow ANSI colors, but
--- two things don't: syntect's code-preview theme (hardcoded default) and the
--- reverse-video hover indicators (a solid block of whatever neon your theme
--- keeps in its blue slot). Those are what this fixes.

local M = {}

local CANDIDATES = { "ghostty", "/Applications/Ghostty.app/Contents/MacOS/ghostty" }
local TM_UUID = "9B7A0C52-6E52-4F1D-8C3B-2A1D5E6F7A8B"

-- (name, scopes, fg key, font style, bg key) — keys into vars
local TM_SCOPES = {
	{ "Comment", "comment, punctuation.definition.comment", "p8", "italic" },
	{ "String", "string", "p2" },
	{ "Number", "constant.numeric", "p3" },
	{ "Constant", "constant.language, constant.character", "p5" },
	{ "Keyword", "keyword, storage.modifier", "p5" },
	{ "Storage", "storage.type", "p4" },
	{ "Function", "entity.name.function, support.function", "p4" },
	{ "Type", "entity.name.type, entity.name.class, support.type, support.class", "p3" },
	{ "Tag", "entity.name.tag", "p1" },
	{ "Attribute", "entity.other.attribute-name", "p3" },
	{ "Object key", "support.type.property-name, meta.object-literal.key", "p6" },
	{ "Variable", "variable", "fg" },
	{ "Invalid", "invalid", "bg", nil, "p1" },
	{ "Inserted", "markup.inserted", "p2" },
	{ "Deleted", "markup.deleted", "p1" },
	{ "Heading", "markup.heading", "p4", "bold" },
	{ "Bold", "markup.bold", nil, "bold" },
	{ "Italic", "markup.italic", nil, "italic" },
	{ "Raw", "markup.raw", "p2" },
	{ "Link", "markup.underline.link", "p6", "underline" },
}

local function tmtheme_path()
	local base = os.getenv("XDG_CACHE_HOME") or (os.getenv("HOME") .. "/.cache")
	return base .. "/yazi-ghostty-flavor", base .. "/yazi-ghostty-flavor/tmtheme.xml"
end

local function norm_hex(value)
	if not value then
		return nil
	end
	local hex = value:match("^#?(%x%x%x%x%x%x)$")
	return hex and ("#" .. hex:lower()) or nil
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

local function parse(text)
	local palette, scalars = {}, {}
	for line in text:gmatch("[^\r\n]+") do
		local key, value = line:match("^%s*([%w%-]+)%s*=%s*(.-)%s*$")
		if key == "palette" and value then
			local idx, hex = value:match("^(%d+)%s*=%s*#?(%x%x%x%x%x%x)$")
			if idx and tonumber(idx) < 16 then
				palette[tonumber(idx)] = "#" .. hex:lower()
			end
		elseif
			key == "background"
			or key == "foreground"
			or key == "cursor-color"
			or key == "selection-background"
			or key == "theme"
		then
			scalars[key] = value
		end
	end
	return palette, scalars
end

--- Read + parse the resolved Ghostty config into a flat vars table
--- (strings only, so it can cross ya.sync). Returns vars or nil, err.
local function compute_vars(explicit)
	local text, err = show_config(explicit)
	if not text then
		return nil, err
	end
	local palette, scalars = parse(text)
	for i = 0, 15 do
		if not palette[i] then
			return nil, "palette slot " .. i .. " missing from ghostty +show-config"
		end
	end
	local vars = {
		theme = (scalars.theme and scalars.theme ~= "") and scalars.theme or "(no theme set)",
		bg = norm_hex(scalars.background) or palette[0],
		fg = norm_hex(scalars.foreground) or palette[7],
		cursor = norm_hex(scalars["cursor-color"]) or norm_hex(scalars.foreground) or palette[7],
		selbg = norm_hex(scalars["selection-background"]) or palette[8],
	}
	for i = 0, 15 do
		vars["p" .. i] = palette[i]
	end
	return vars
end

local function render_tmtheme(vars)
	local parts = {}
	for _, s in ipairs(TM_SCOPES) do
		local name, scopes, fg, style, bg = s[1], s[2], s[3], s[4], s[5]
		local settings = ""
		if fg then
			settings = settings .. "\n\t\t\t\t<key>foreground</key><string>" .. vars[fg] .. "</string>"
		end
		if bg then
			settings = settings .. "\n\t\t\t\t<key>background</key><string>" .. vars[bg] .. "</string>"
		end
		if style then
			settings = settings .. "\n\t\t\t\t<key>fontStyle</key><string>" .. style .. "</string>"
		end
		parts[#parts + 1] = "\t\t<dict>\n\t\t\t<key>name</key><string>"
			.. name
			.. "</string>\n\t\t\t<key>scope</key><string>"
			.. scopes
			.. "</string>\n\t\t\t<key>settings</key>\n\t\t\t<dict>"
			.. settings
			.. "\n\t\t\t</dict>\n\t\t</dict>"
	end

	return '<?xml version="1.0" encoding="UTF-8"?>\n'
		.. '<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">\n'
		.. '<!-- GENERATED by ghostty-flavor.yazi from Ghostty theme "'
		.. vars.theme
		.. '" - do not edit. -->\n<plist version="1.0">\n<dict>\n'
		.. "\t<key>name</key><string>Ghostty "
		.. vars.theme
		.. "</string>\n\t<key>uuid</key><string>"
		.. TM_UUID
		.. "</string>\n\t<key>settings</key>\n\t<array>\n\t\t<dict>\n\t\t\t<key>settings</key>\n\t\t\t<dict>\n"
		.. "\t\t\t\t<key>background</key><string>" .. vars.bg .. "</string>\n"
		.. "\t\t\t\t<key>foreground</key><string>" .. vars.fg .. "</string>\n"
		.. "\t\t\t\t<key>caret</key><string>" .. vars.cursor .. "</string>\n"
		.. "\t\t\t\t<key>selection</key><string>" .. vars.selbg .. "</string>\n"
		.. "\t\t\t\t<key>lineHighlight</key><string>" .. vars.selbg .. "</string>\n"
		.. "\t\t\t\t<key>invisibles</key><string>" .. vars.p8 .. "</string>\n"
		.. "\t\t\t</dict>\n\t\t</dict>\n"
		.. table.concat(parts, "\n")
		.. "\n\t</array>\n</dict>\n</plist>\n"
end

local function write_tmtheme(vars)
	local dir, path = tmtheme_path()
	local mk = Command("mkdir"):arg("-p"):arg(dir):output()
	if not (mk and mk.status and mk.status.success) then
		return nil, "mkdir -p " .. dir .. " failed"
	end
	local content = render_tmtheme(vars)
	local f = io.open(path, "r")
	if f then
		local existing = f:read("*a")
		f:close()
		if existing == content then
			return path
		end
	end
	local w, err = io.open(path, "w")
	if not w then
		return nil, "can't write " .. path .. ": " .. tostring(err)
	end
	w:write(content)
	w:close()
	return path
end

--- Apply the palette to yazi's live theme. MUST run in a sync context.
local function apply_theme(vars)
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

-- entry() runs async; theme mutation has to hop back onto the sync side.
local apply_in_sync = ya.sync(function(self, vars)
	return apply_theme(vars)
end)

function M:setup(opts)
	self.ghostty = opts and opts.ghostty or nil
	local vars, err = compute_vars(self.ghostty)
	if not vars then
		ya.err("ghostty-flavor: " .. err)
		return
	end
	local tmtheme, werr = write_tmtheme(vars)
	if not tmtheme then
		ya.err("ghostty-flavor: " .. werr)
		return
	end
	local failed = apply_theme(vars)
	if #failed > 0 then
		ya.err("ghostty-flavor: some theme groups failed to apply: " .. table.concat(failed, ", "))
	end
	ya.dbg('ghostty-flavor: applied theme "' .. vars.theme .. '"')
end

function M:entry(_)
	ya.dbg("ghostty-flavor: entry() fired")
	local vars, err = compute_vars(self.ghostty)
	if not vars then
		ya.notify({ title = "ghostty-flavor", content = tostring(err), level = "error", timeout = 5 })
		return
	end
	local tmtheme, werr = write_tmtheme(vars)
	if not tmtheme then
		ya.notify({ title = "ghostty-flavor", content = tostring(werr), level = "error", timeout = 5 })
		return
	end
	apply_in_sync(vars)
	ya.notify({
		title = "ghostty-flavor",
		content = 'synced to "' .. vars.theme .. '" — UI live now, previews on restart',
		level = "info",
		timeout = 5,
	})
end

return M
