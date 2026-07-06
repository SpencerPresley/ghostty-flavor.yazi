--- Pure parsing of `ghostty +show-config` output into a palette vars table.
--- No yazi globals — testable with plain Lua (see tests/run.lua).

local M = {}

--- "#AaBbCc" / "aabbcc" -> "#aabbcc"; anything else -> nil.
function M.norm_hex(value)
	if not value then
		return nil
	end
	local hex = value:match("^#?(%x%x%x%x%x%x)$")
	return hex and ("#" .. hex:lower()) or nil
end

--- Split resolved-config text into palette (0-15 -> "#rrggbb") and the
--- scalar keys we care about. Unknown keys and junk lines are ignored.
function M.parse(text)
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

--- Resolved-config text -> flat vars table (strings only, so it can cross
--- ya.sync): p0..p15, bg, fg, cursor, selbg, theme. Returns nil, err if the
--- palette is incomplete.
function M.compute_vars(text)
	local palette, scalars = M.parse(text)
	for i = 0, 15 do
		if not palette[i] then
			return nil, "palette slot " .. i .. " missing from ghostty +show-config"
		end
	end
	local vars = {
		theme = (scalars.theme and scalars.theme ~= "") and scalars.theme or "(no theme set)",
		bg = M.norm_hex(scalars.background) or palette[0],
		fg = M.norm_hex(scalars.foreground) or palette[7],
		cursor = M.norm_hex(scalars["cursor-color"]) or M.norm_hex(scalars.foreground) or palette[7],
		selbg = M.norm_hex(scalars["selection-background"]) or palette[8],
	}
	for i = 0, 15 do
		vars["p" .. i] = palette[i]
	end
	return vars
end

return M
