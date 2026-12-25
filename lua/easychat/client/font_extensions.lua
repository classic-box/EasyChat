local fonts = {}
local surface_CreateFont = surface.CreateFont

function surface.CreateFont(font_name, font_data)
	-- why would you want ascii only?
	font_data.extended = true

	-- this can error even with native gmod fonts
	-- possible cause: not enough memory ?
	local success = ProtectedCall(surface_CreateFont, font_name, font_data)

	if success then
		fonts[string.lower(font_name)] = font_data
	end
end

function surface.GetLuaFonts()
	return fonts
end
