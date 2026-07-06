-- Plain-Lua tests for the pure modules (no yazi runtime needed):
--   lua tests/run.lua
-- Run from the repo root.

package.path = "./?.lua;" .. package.path
local palette = require("palette")
local tmtheme = require("tmtheme")

local passed = 0
local function ok(cond, msg)
	if not cond then
		io.stderr:write("FAIL: " .. msg .. "\n")
		os.exit(1)
	end
	passed = passed + 1
end

-- fixture: shaped like real `ghostty +show-config` output
local lines = {}
for i = 0, 15 do
	lines[#lines + 1] = string.format("palette = %d=#%02x%02x%02x", i, i, i, i)
end
lines[#lines + 1] = "background = #191323"
lines[#lines + 1] = "foreground = CCCCCC"
lines[#lines + 1] = "cursor-color = #e07d13"
lines[#lines + 1] = "selection-background = #220525"
lines[#lines + 1] = "theme = Banana Blueberry"
lines[#lines + 1] = "font-family = Hack Nerd Font"
lines[#lines + 1] = "not a config line"
local FIXTURE = table.concat(lines, "\n")

-- norm_hex
ok(palette.norm_hex("#AaBbCc") == "#aabbcc", "norm_hex lowercases")
ok(palette.norm_hex("aabbcc") == "#aabbcc", "norm_hex adds #")
ok(palette.norm_hex("") == nil, "norm_hex rejects empty")
ok(palette.norm_hex("red") == nil, "norm_hex rejects names")
ok(palette.norm_hex("#aabbccdd") == nil, "norm_hex rejects 8-digit")

-- parse
local pal, scalars = palette.parse(FIXTURE)
for i = 0, 15 do
	ok(pal[i] ~= nil, "palette slot " .. i .. " parsed")
end
ok(pal[15] == "#0f0f0f", "palette hex normalized")
ok(scalars.theme == "Banana Blueberry", "theme parsed")
ok(scalars["font-family"] == nil, "unrelated keys ignored")

-- compute_vars
local vars = palette.compute_vars(FIXTURE)
ok(vars.bg == "#191323", "bg from background")
ok(vars.fg == "#cccccc", "fg normalized from unprefixed hex")
ok(vars.selbg == "#220525", "selbg from selection-background")
ok(vars.p8 == "#080808", "p8 present")

-- compute_vars fallbacks
local vars2 = palette.compute_vars(table.concat(lines, "\n", 1, 16))
ok(vars2.theme == "(no theme set)", "theme fallback")
ok(vars2.bg == vars2.p0, "bg falls back to p0")
ok(vars2.selbg == vars2.p8, "selbg falls back to p8")

-- compute_vars incomplete palette
local bad, err = palette.compute_vars("background = #000000")
ok(bad == nil and err:match("palette slot"), "incomplete palette errors")

-- tmtheme render
local xml = tmtheme.render(vars)
ok(xml:match('^<%?xml version="1.0"'), "xml declaration")
ok(xml:match("<key>background</key><string>#191323</string>"), "global bg present")
ok(xml:match("Ghostty Banana Blueberry"), "theme name in tmtheme")
ok(select(2, xml:gsub("<dict>", "")) == select(2, xml:gsub("</dict>", "")), "balanced <dict> tags")
ok(select(2, xml:gsub("<string>", "")) == select(2, xml:gsub("</string>", "")), "balanced <string> tags")
ok(xml:sub(-1) == "\n", "trailing newline")
for _, s in ipairs(tmtheme.SCOPES) do
	ok(xml:match("<string>" .. s[1] .. "</string>"), "scope rendered: " .. s[1])
end

print("OK — " .. passed .. " assertions passed")
